# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Build one reviewed console image and verify its complete QEMU transcript."""
import fcntl
from hashlib import sha256
import json
import os
from pathlib import Path
import re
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
    require(1 <= rx_size <= 8192 and len(raw) <= 65536, 'invalid image or transcript size')
    lines = raw.splitlines()
    count = len(lines) - len(BOOT) - 5
    require(0 <= count <= MAX_WRITES, 'invalid number of console records')
    rows = [json.loads(line, object_pairs_hook=record) for line in lines]
    require(all(isinstance(row, dict) for row in rows), 'expected serial records')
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
    ready, task, *writes, exited, released, passed = rows[len(BOOT):]
    check(ready, 'kernel.console_vessel.ready', arch='x86_64', vector=243, grant=5,
          image_bytes=rx_size, entry=ENTRY, max_writes=MAX_WRITES, max_bytes=MAX_BYTES)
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
    check(passed, 'kernel.console_vessel.passed', terminal=True)
    return bytes(output), code


def build(root, program, digest, stage):
    # xtask owns approval, ELF inspection and wrapping. Its build directory
    # is shared. Serialize kit builds and boot a private snapshot of the disk.
    build_dir = root / 'build'
    build_dir.mkdir(exist_ok=True)
    lock = os.open(build_dir, os.O_DIRECTORY | os.O_RDONLY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        result = subprocess.run(
            ['cargo', 'xtask', 'console-vessel-image', program.absolute(), digest],
            cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False)
        if result.returncode:
            sys.stderr.buffer.write(result.stdout[-4096:])
            raise ValueError('console image build failed')
        receipt = re.findall(
            rf'^Console vessel inspected: sha256={digest} rx_bytes=([0-9]{{1,4}}) entry={ENTRY:#x}$'.encode(),
            result.stdout, re.MULTILINE)
        require(len(receipt) == 1 and 1 <= int(receipt[0]) <= 8192, 'invalid ELF inspection result')
        disk = (build_dir / 'console-vessel-test.img').read_bytes()
        verified = f'Console vessel disk verified: sha256={sha256(disk).hexdigest()}'
        require(result.stdout.splitlines().count(verified.encode()) == 1, 'unverified boot disk')
        (stage / 'guest.img').write_bytes(disk)
        return int(receipt[0])
    finally:
        os.close(lock)


def run(args):
    require(len(args) == 3 and args[0] == '--sha256', 'expected --sha256 HEX PROGRAM.elf')
    _, digest, path = args
    require(re.fullmatch('[0-9a-f]{64}', digest), 'expected 64 lowercase hex digits')
    require(os.environ.get('ANOMALOUS_ROOT'), 'set ANOMALOUS_ROOT to a trusted OS checkout')
    root = Path(os.environ['ANOMALOUS_ROOT']).resolve()
    require((root / 'tools/xtask/Cargo.toml').is_file(), 'invalid ANOMALOUS_ROOT')
    with tempfile.TemporaryDirectory(prefix='dimension-vessel-') as directory:
        size = build(root, Path(path), digest, Path(directory))
        vm = subprocess.run([
            'qemu-system-x86_64', '-machine', 'q35', '-accel', 'tcg', '-m', '96M',
            '-drive', 'format=raw,file=guest.img,snapshot=on', '-nic', 'none', '-no-reboot',
            '-display', 'none', '-monitor', 'none', '-serial', 'stdio',
            '-device', 'isa-debug-exit,iobase=0xf4,iosize=0x04',
        ], cwd=directory, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, timeout=75, check=False)
        if vm.returncode != 33:
            reason = re.search(rb'"reason":"([a-z0-9_]+)"', vm.stdout)
            detail = f' ({reason[1].decode()})' if reason else ''
            raise ValueError(f'QEMU stopped with status {vm.returncode}{detail}')
        return verify(vm.stdout, size)


if __name__ == '__main__':
    try:
        stdout, status = run(sys.argv[1:])
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print(f'dimension vessel-run: {error}', file=sys.stderr)
        sys.exit(125)
    sys.stdout.buffer.write(stdout)
    sys.exit(status & 255)
