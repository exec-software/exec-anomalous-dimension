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

from vessel_run import (BOOT, MAX_WRITES, QEMU, build_disk, check, integer, os_checkout,
                        record, require, stage_disk, verify_boot, verify_task)

MAX_PROGRAMS = 8
MAX_FILE = 65536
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


def program(path):
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK), 'rb') as source:
        info = os.fstat(source.fileno())
        require(stat.S_ISREG(info.st_mode) and 4096 < info.st_size <= MAX_FILE,
                'expected a regular ELF of 4097..65536 bytes')
        data = source.read(MAX_FILE + 1)
    require(len(data) == info.st_size, 'program size changed')
    return data


def exchange(read, send, programs):
    """Send only on request, after checking the preceding boot or task."""
    require(1 <= len(programs) <= MAX_PROGRAMS, 'expected 1..8 programs')
    initial = verify_boot([read() for _ in BOOT])
    ready = read()
    check(ready, 'kernel.console_loader.ready', transport='com1',
          approved=integer(ready, 'approved', 1, MAX_PROGRAMS),
          max_programs=MAX_PROGRAMS, max_file_bytes=MAX_FILE)
    send(b'NYC1' + struct.pack('<I', len(programs)))

    output = bytearray()
    status = 0
    for index, data in enumerate(programs, 1):
        check(read(), 'kernel.console_loader.request', index=index)
        send(b'ELF1' + struct.pack('<I', len(data)) + data + b'END1')
        check(read(), 'kernel.console_loader.accepted', index=index, input_bytes=len(data),
              sha256=sha256(data).hexdigest(), source_released=True)
        # The inspected ELF64 profile puts RX first. Compare its p_filesz
        # with the actual mapping reported by the guest for this task.
        phoff = int.from_bytes(data[32:40], 'little')
        require(64 <= phoff <= len(data) - 56, 'invalid ELF program table')
        rx_size = int.from_bytes(data[phoff + 32:phoff + 40], 'little')
        task = [read(), read()]
        for _ in range(MAX_WRITES + 1):
            row = read()
            task.append(row)
            if row.get('event') != 'kernel.console_vessel.write':
                break
        else:
            raise ValueError('too many console writes')
        task.append(read())
        text, code = verify_task(task, rx_size, initial)
        output.extend(text)
        status = status or code
    check(read(), 'kernel.console_loader.passed', terminal=True)
    require(len(set(programs)) <= ready['approved'], 'more distinct programs than approvals')
    return bytes(output), status


def session(stage, programs):
    """Use a private COM1 socket and one absolute deadline for the entire boot."""
    deadline = time.monotonic() + 75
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
        if row.get('event') == 'kernel.ny_vessel.failed':
            reason = row.get('reason')
            require(isinstance(reason, str) and re.fullmatch('[a-z0-9_]+', reason),
                    'invalid guest failure')
            raise ValueError(f'kernel refused session ({reason})')
        return row

    with host, uart, subprocess.Popen(
            [*QEMU, '-chardev', f'socket,id=uart,fd={uart.fileno()}', '-serial', 'chardev:uart'],
            pass_fds=(uart.fileno(),), cwd=stage, stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL) as vm:
        uart.close()
        try:
            result = exchange(read, send, programs)
            host.settimeout(remaining())
            require(not pending and not host.recv(1), 'unexpected trailing serial output')
            code = vm.wait(timeout=remaining())
            require(code == 33, f'QEMU stopped with status {code}')
            return result, log
        finally:
            if vm.poll() is None:
                vm.kill()


def launch(args):
    transcript = None
    if len(args) >= 2 and args[0] == '--transcript':
        transcript = Path(args[1])
        args = args[2:]
    require(4 <= len(args) <= MAX_PROGRAMS + 3 and args[0] == '--sha256',
            'expected --sha256 HEX DISK.img and 1..8 programs')
    digest = digest_arg(args[1])
    disk, *files = map(Path, args[2:])
    if transcript is not None:
        destination(transcript, [disk, *files])
    with tempfile.TemporaryDirectory(prefix='dimension-launch-') as directory:
        stage = Path(directory)
        stage_disk(stage, disk, digest)
        result, log = session(stage, [program(path) for path in files])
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
