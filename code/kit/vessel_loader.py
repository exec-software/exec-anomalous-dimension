# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Build a reviewed console catalog or send selected ELFs to a booted guest."""
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import socket
import stat
import struct
import subprocess
import sys
import tempfile
import time

from vessel_run import (MAX_WRITES, QEMU, build_disk, check, integer, os_checkout,
                        record, require, stage_disk, verify_boot, verify_task)

MAX_PROGRAMS = 8
MAX_LEGACY_FILE = 65536
MAX_EXPANDED_FILE = 262144
MAX_INPUT = 65536
LAYOUTS = {0x600000003000: 'compact', 0x600000009000: 'large', 0x600000021000: 'expanded'}
MAX_LINE = 2048
MAX_LOG = 256 * 1024


def digest_arg(value):
    require(re.fullmatch('[0-9a-f]{64}', value), 'expected 64 lowercase hex digits')
    return value


def destination(path, inputs):
    require(not path.is_symlink() and (not path.exists() or path.is_file()),
            'expected a regular output file')
    require(all(path.resolve() != item.resolve() for item in inputs), 'output would replace input')
    return path


def publish(path, data):
    # Keep a previous disk or transcript intact on failed checks or short writes.
    output = tempfile.NamedTemporaryFile(dir=path.parent, delete=False)
    try:
        with output:
            output.write(data)
        os.replace(output.name, path)
    except BaseException:
        Path(output.name).unlink(missing_ok=True)
        raise


def build(args):
    require(5 <= len(args) <= 2 + 3 * MAX_PROGRAMS and (len(args) - 2) % 3 == 0
            and args[0] == '-o', 'expected -o DISK.img and 1..8 --sha256 HEX PROGRAM.elf groups')
    root = os_checkout()
    inputs = []
    for i in range(2, len(args), 3):
        option, digest, path = args[i:i + 3]
        require(option == '--sha256', 'expected --sha256 HEX PROGRAM.elf')
        inputs.extend([Path(path).absolute(), digest_arg(digest)])
    internal = root / 'build/console-loader-test.img'
    path = destination(Path(args[1]), [*inputs[::2], internal])
    disk, _ = build_disk(root, 'loader', inputs)
    publish(path, disk)
    return (sha256(disk).hexdigest() + '\n').encode(), 0


def snapshot(path, minimum, kind, maximum=MAX_INPUT):
    # Avoid opening devices. Recheck the descriptor in case the path changed.
    require(path.is_file(), f'expected a regular {kind}')
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK), 'rb') as source:
        info = os.fstat(source.fileno())
        require(stat.S_ISREG(info.st_mode) and minimum <= info.st_size <= maximum,
                f'expected a regular {kind} of {minimum}..{maximum} bytes')
        data = source.read(maximum + 1)
    require(len(data) == info.st_size, f'{kind} size changed')
    return data


def program_layout(data):
    # A small image can still need a large arena or the expanded stack.
    # This preflight only checks transfer bounds. The guest authenticates
    # the entire file and uses the map in its own catalog.
    phoff = int.from_bytes(data[32:40], 'little')
    require(phoff == 64 and len(data) >= 4097, 'expected a regular ELF with two program headers')
    state = struct.unpack_from('<Q', data, phoff + 56 + 16)[0]
    require(state in LAYOUTS, 'invalid ELF state address')
    layout = LAYOUTS[state]
    limit = MAX_EXPANDED_FILE if layout == 'expanded' else MAX_LEGACY_FILE
    require(len(data) <= limit, f'expected a regular ELF of 4097..{limit} bytes')
    return layout


def exchange(read, send, programs, inputs=None):
    """Send only on request, after checking the preceding boot or task."""
    require(1 <= len(programs) <= MAX_PROGRAMS, 'expected 1..8 programs')
    if inputs is None:
        inputs = [None] * len(programs)
    require(len(inputs) == len(programs) and all(
        blob is None or len(blob) <= MAX_INPUT for blob in inputs), 'invalid task inputs')
    initial = verify_boot(read)
    ready = read()
    # An expanded catalog can also be used to launch only older programs.
    capacity = integer(ready, 'max_file_bytes', MAX_LEGACY_FILE, MAX_EXPANDED_FILE)
    require(capacity in (MAX_LEGACY_FILE, MAX_EXPANDED_FILE), 'invalid loader file limit')
    check(ready, 'kernel.console_loader.ready', transport='com1',
          approved=integer(ready, 'approved', 1, MAX_PROGRAMS),
          max_programs=MAX_PROGRAMS, max_file_bytes=capacity)
    layouts = [program_layout(data) for data in programs]
    require('expanded' not in layouts or capacity == MAX_EXPANDED_FILE,
            'expanded programs require an expanded catalog')
    send(b'NYC1' + struct.pack('<I', len(programs)))

    output = bytearray()
    status = 0
    for index, data in enumerate(programs, 1):
        check(read(), 'kernel.console_loader.request', index=index)
        blob = inputs[index - 1]
        recipient = sha256(data).digest()
        prefix = b'ELF1' if blob is None else b'ELF2'
        send(prefix + struct.pack('<I', len(data)) + data + b'END1')
        if blob is not None:
            # A trusted guest must confirm this particular approved ELF
            # before it receives even the first byte of the selected file.
            check(read(), 'kernel.console_loader.input_requested', index=index,
                  max_bytes=MAX_INPUT, recipient=recipient.hex())
            digest = sha256(blob).digest()
            send(b'INP1' + struct.pack('<II', len(blob), index) + recipient + digest + blob + b'END1')
        check(read(), 'kernel.console_loader.accepted', index=index, input_bytes=len(data),
              sha256=recipient.hex(), source_released=True)
        if blob is not None:
            check(read(), 'kernel.console_loader.input_ready', index=index, source_released=True,
                  bytes=len(blob), sha256=digest.hex())
        rx_size = struct.unpack_from('<Q', data, 64 + 32)[0]
        task = [read(), read()]
        for _ in range(MAX_WRITES + 1):
            row = read()
            task.append(row)
            if row.get('event') != 'kernel.console_vessel.write':
                break
        else:
            raise ValueError('too many console writes')
        task.append(read())
        text, code = verify_task(task, rx_size, initial, layout=layouts[index - 1])
        output.extend(text)
        status = status or code
    check(read(), 'kernel.console_loader.passed', terminal=True)
    require(len(set(programs)) <= ready['approved'], 'more distinct programs than approvals')
    return bytes(output), status


def run_serial(stage, interact, expected_status, *, timeout=75):
    """Use a private COM1 socket and one absolute deadline for the entire boot."""
    deadline = time.monotonic() + timeout
    log = bytearray()
    pending = bytearray()
    host, uart = socket.socketpair()

    def remaining():
        seconds = deadline - time.monotonic()
        require(seconds > 0, 'console session timed out')
        return seconds

    def send(data):
        host.settimeout(remaining())
        host.sendall(data)

    def read():
        while b'\n' not in pending:
            require(len(pending) < MAX_LINE, 'oversized serial record')
            host.settimeout(remaining())
            chunk = host.recv(4096)
            require(chunk, 'incomplete console session')
            pending.extend(chunk)
        size = pending.index(b'\n') + 1
        require(size <= MAX_LINE and len(log) + size <= MAX_LOG, 'oversized transcript')
        line = pending[:size]
        del pending[:size]
        log.extend(line)
        row = json.loads(line, object_pairs_hook=record)
        require(isinstance(row, dict), 'expected a serial record')
        return row

    with host, uart, subprocess.Popen(
            [*QEMU, '-chardev', f'socket,id=uart,fd={uart.fileno()}', '-serial', 'chardev:uart'],
            pass_fds=(uart.fileno(),), cwd=stage, stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL) as vm:
        uart.close()
        try:
            result = interact(read, send)
            host.settimeout(remaining())
            require(not pending and not host.recv(1), 'unexpected trailing serial output')
            code = vm.wait(timeout=remaining())
            require(code == expected_status, f'QEMU stopped with status {code}')
            return result, log
        finally:
            if vm.poll() is None:
                vm.kill()


def session(stage, programs, inputs=None):
    def interact(receive, send):
        def read():
            row = receive()
            if row.get('event') == 'kernel.ny_vessel.failed':
                reason = row.get('reason')
                require(isinstance(reason, str) and re.fullmatch('[a-z0-9_]+', reason),
                        'invalid guest failure')
                raise ValueError(f'kernel refused session ({reason})')
            return row

        return exchange(read, send, programs, inputs)

    # A full expanded batch can move 2.5 MiB over an emulated COM1.
    # Charge only locally selected bytes, once. No receipt resets the clock.
    payload = sum(map(len, programs)) + sum(len(blob) for blob in inputs or () if blob)
    timeout = max(75, 30 + (payload + 8191) // 8192)
    return run_serial(stage, interact, 33, timeout=timeout)


def launch(args):
    transcript = None
    if len(args) >= 2 and args[0] == '--transcript':
        transcript = Path(args[1])
        args = args[2:]
    require(len(args) >= 4 and args[0] == '--sha256',
            'expected --sha256 HEX DISK.img followed by 1..8 [--input FILE] PROGRAM.elf groups')
    digest = digest_arg(args[1])
    disk = Path(args[2])
    files, inputs = [], []
    items = iter(args[3:])
    for item in items:
        require(len(files) < MAX_PROGRAMS, 'expected 1..8 programs')
        source = None
        if item == '--input':
            value = next(items, None)
            item = next(items, None)
            require(value and not value.startswith('--') and item, 'expected --input FILE PROGRAM.elf')
            source = Path(value)
        require(not item.startswith('--'), 'expected a program path')
        files.append(Path(item))
        inputs.append(source)
    if transcript is not None:
        destination(transcript, [disk, *files, *(p for p in inputs if p is not None)])
    with tempfile.TemporaryDirectory(prefix='dimension-launch-') as directory:
        stage = Path(directory)
        stage_disk(stage, disk, digest)
        programs = [snapshot(path, 4097, 'ELF', MAX_EXPANDED_FILE) for path in files]
        for program in programs:
            program_layout(program)
        data = [snapshot(path, 0, 'input file') if path is not None else None for path in inputs]
        result, log = session(stage, programs, data)
    if transcript is not None:
        publish(transcript, log)
    return result


if __name__ == '__main__':
    command = sys.argv[1]
    try:
        stdout, status = {'vessel-loader': build, 'vessel-launch': launch}[command](sys.argv[2:])
    except (ValueError, OSError, subprocess.SubprocessError, RuntimeError) as error:
        print(f'dimension {command}: {error}', file=sys.stderr)
        sys.exit(125)
    sys.stdout.buffer.write(stdout)
    sys.exit(status & 255)
