# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Build one reviewed console image and verify its complete QEMU transcript."""
import fcntl
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tempfile

BOOT = [
    'boot.kernel.enter', 'kernel.fault_path.ready', 'boot.omen.accepted',
    'boot.memory.map', 'kernel.memory.ready', 'boot.display.ready', 'boot.ready',
]
MAX_WRITES = 15
MAX_BYTES = 511
ENTRY = 0x600000001000
DISK_BYTES = 16 * 1024 * 1024


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def record(pairs):
    fields = dict(pairs)
    require(len(fields) == len(pairs), 'duplicate record field')
    return fields


def check(row, event, **fields):
    require(isinstance(row, dict), 'expected a serial record')
    expected_fields = dict(schema=1, level='info', event=event, **fields)
    require(row.keys() == expected_fields.keys(), f'{event} field set changed')
    for key, expected in expected_fields.items():
        value = row.get(key)
        require(type(value) is type(expected) and value == expected, f'{event} has invalid {key}')


def integer(row, key, low, high):
    value = row.get(key)
    require(type(value) is int and low <= value <= high, f'invalid {key}')
    return value


def verify(raw, rx_size):
    """Return console bytes and signed status only after successful retirement."""
    require(len(raw) <= 65536, 'oversized transcript')
    lines = raw.splitlines()
    count = len(lines) - len(BOOT) - 5
    require(0 <= count <= MAX_WRITES + 1, 'invalid transcript length')
    rows = [json.loads(line, object_pairs_hook=record) for line in lines]
    require(all(isinstance(row, dict) for row in rows), 'expected serial records')
    records = iter(rows[:-1])
    initial = verify_boot(records.__next__)
    output = verify_task(list(records), rx_size, initial)
    check(rows[-1], 'kernel.console_vessel.passed', terminal=True)
    return output


def verify_boot(read):
    rows = [read() for _ in BOOT]
    # Recent kernels report the NIC probe. QEMU always runs with -nic none.
    if rows[5].get('event') == 'kernel.network_device':
        check(rows.pop(5), 'kernel.network_device', opened=False, refusal='absent',
              mac='00:00:00:00:00:00', buffers=0, kept=False)
        rows.append(read())
    # Keep the same boot prerequisites and frame ledger as the OS Ny proof.
    check(rows[0], BOOT[0], arch='x86_64')
    check(rows[1], BOOT[1], vectors=32, tss=True, double_fault_ist=1, nmi_ist=2, nmi_masked=True)
    check(rows[2], BOOT[2], version=2, boot_drive=128)
    initial = integer(rows[4], 'free_frames', 1, 2**20)
    check(rows[3], BOOT[3], regions=integer(rows[3], 'regions', 1, 64), usable_bytes=initial * 4096)
    check(rows[4], BOOT[4], frame_size=4096, address_limit=2**32, total_frames=2**20,
          free_frames=initial, unavailable_frames=2**20 - initial, data_owned_frames=0,
          table_owned_frames=0)
    check(rows[5], BOOT[5], width=1024, height=768, pitch=3072, bpp=24)
    check(rows[6], BOOT[6], control_abi='0.1', framebuffer=True)
    return initial


def verify_task(rows, rx_size, initial, *, layout='compact'):
    count = len(rows) - 4
    require(0 <= count <= MAX_WRITES, 'invalid number of console records')
    ready, task, *writes, exited, released = rows
    # During replay the approved artifact is the entire disk. There is no
    # separate ELF receipt, so validate the reported size against the ABI.
    limits = {'compact': 8192, 'large': 32768, 'expanded': 131072}
    require(layout in limits, 'invalid console layout')
    size = integer(ready, 'image_bytes', 1, limits[layout])
    require(rx_size is None or size == rx_size, 'ELF and guest image sizes disagree')
    check(ready, 'kernel.console_vessel.ready', arch='x86_64', vector=243, grant=5,
          image_bytes=size, entry=ENTRY, max_writes=MAX_WRITES, max_bytes=MAX_BYTES,
          **({} if layout == 'compact' else {'layout': layout}))
    check(task, 'kernel.ny_vessel.task.entered', run='console', origin='user', grant=5,
          mappings=3, code_permissions='user_rx', writable_permissions='user_rw_nx',
          stack_permissions='user_rw_nx', guards_absent=True)

    output = bytearray()
    for sequence, row in enumerate(writes, 1):
        length = integer(row, 'bytes', 1, MAX_BYTES)
        encoded = row.get('hex')
        require(isinstance(encoded, str) and len(encoded) == 2 * length
                and re.fullmatch('[0-9a-f]+', encoded), 'invalid console hex')
        check(row, 'kernel.console_vessel.write', sequence=sequence, bytes=length, hex=encoded)
        data = bytes.fromhex(encoded)
        require(b'\0' not in data, 'NUL in console text')
        data.decode('utf-8')  # Each write must be complete on its own.
        output.extend(data)
    code = integer(exited, 'code', -(2**31), 2**31 - 1)
    check(exited, 'kernel.console_vessel.exited', code=code, sequence=count + 1, bytes=len(output),
          body_copies=count + 1, reply_copies=count, terminal_reply_copied=False)
    check(released, 'kernel.ny_vessel.released', initial_free_frames=initial,
          free_frames=initial, data_owned_frames=0,
          table_owned_frames=0, active_circles=0, active_tasks=0, active_mappings=0,
          channel_retired=True, region_wiped=True, transition_stack_wiped=True)
    return bytes(output), code


def read_disk(path):
    # Take one bounded regular-file snapshot. Boot exactly the bytes hashed,
    # even if the file is replaced between review and emulator startup.
    require(path.is_file(), 'expected a regular console image')
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK), 'rb') as source:
        info = os.fstat(source.fileno())
        require(stat.S_ISREG(info.st_mode) and info.st_size == DISK_BYTES,
                'expected a 16 MiB console disk')
        disk = source.read(DISK_BYTES + 1)
    require(len(disk) == DISK_BYTES, 'console disk size changed')
    return disk


def os_checkout():
    require(os.environ.get('ANOMALOUS_ROOT'), 'set ANOMALOUS_ROOT to a trusted OS checkout')
    root = Path(os.environ['ANOMALOUS_ROOT']).resolve()
    require((root / 'tools/xtask/Cargo.toml').is_file(), 'invalid ANOMALOUS_ROOT')
    return root


def build_disk(root, profile, inputs):
    # xtask owns approval, ELF inspection and wrapping. Its build directory
    # is shared. Serialize kit builds and boot a private snapshot of the disk.
    build_dir = root / 'build'
    build_dir.mkdir(exist_ok=True)
    lock = os.open(build_dir, os.O_DIRECTORY | os.O_RDONLY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        result = subprocess.run(
            ['cargo', 'xtask', f'console-{profile}-image', *inputs],
            cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False)
        if result.returncode:
            sys.stderr.buffer.write(result.stdout[-4096:])
            raise ValueError('console image build failed')
        disk = read_disk(build_dir / f'console-{profile}-test.img')
        verified = f'Console {profile} disk verified: sha256={sha256(disk).hexdigest()}'
        require(result.stdout.splitlines().count(verified.encode()) == 1, 'unverified boot disk')
        return disk, result.stdout
    finally:
        os.close(lock)


def build(root, program, digest, stage):
    disk, log = build_disk(root, 'vessel', [program.absolute(), digest])
    receipt = re.findall(
        rf'^Console vessel inspected: sha256={digest} rx_bytes=([0-9]{{1,4}}) entry={ENTRY:#x}$'.encode(),
        log, re.MULTILINE)
    require(len(receipt) == 1 and 1 <= int(receipt[0]) <= 8192, 'invalid ELF inspection result')
    (stage / 'guest.img').write_bytes(disk)
    return int(receipt[0])


def stage_disk(stage, path, digest):
    disk = read_disk(path)
    require(sha256(disk).hexdigest() == digest, 'console disk SHA-256 mismatch')
    (stage / 'guest.img').write_bytes(disk)


QEMU = [
    'qemu-system-x86_64', '-machine', 'q35', '-accel', 'tcg', '-m', '96M',
    '-drive', 'format=raw,file=guest.img,snapshot=on', '-nic', 'none', '-no-reboot',
    '-display', 'none', '-monitor', 'none', '-device', 'isa-debug-exit,iobase=0xf4,iosize=0x04',
]


def run(command, args):
    require(command in ('vessel-run', 'vessel-replay'), 'unknown vessel command')
    replay = command == 'vessel-replay'
    artifact = 'DISK.img' if replay else 'PROGRAM.elf'
    require(len(args) == 3 and args[0] == '--sha256', f'expected --sha256 HEX {artifact}')
    _, digest, path = args
    require(re.fullmatch('[0-9a-f]{64}', digest), 'expected 64 lowercase hex digits')
    with tempfile.TemporaryDirectory(prefix='dimension-vessel-') as directory:
        stage = Path(directory)
        if replay:
            stage_disk(stage, Path(path), digest)
            size = None
        else:
            size = build(os_checkout(), Path(path), digest, stage)
        vm = subprocess.run([*QEMU, '-serial', 'stdio'], cwd=directory, stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, timeout=75, check=False)
        if vm.returncode != 33:
            reason = re.search(rb'"reason":"([a-z0-9_]+)"', vm.stdout)
            detail = f' ({reason[1].decode()})' if reason else ''
            raise ValueError(f'QEMU stopped with status {vm.returncode}{detail}')
        return verify(vm.stdout, size)


if __name__ == '__main__':
    try:
        command = sys.argv[1] if len(sys.argv) > 1 else 'vessel-run'
        stdout, status = run(command, sys.argv[2:])
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print(f'dimension {command}: {error}', file=sys.stderr)
        sys.exit(125)
    sys.stdout.buffer.write(stdout)
    sys.exit(status & 255)
