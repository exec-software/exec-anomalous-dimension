# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Build a reviewed console catalog or send selected ELFs to a booted guest."""
from base64 import b64decode, b64encode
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
MAX_OUTPUT = 4096
MAX_RESULT = 65536
RESULT_CHUNK = 512
OUTPUT_CHUNK = 372
OUTPUT_PREFIXES = (b'DMO1+', b'DMO1=')
WRITABLE_MARKERS = {b'__dimension_writable_v1\0': MAX_OUTPUT, b'__dimension_writable_v2\0': MAX_RESULT}
STARTUP_MARKER = b'__dimension_startup_v1\0'
BINDINGS = {b'anomalous_ny_vessel_large\0': 'large', b'anomalous_ny_vessel_expanded\0': 'expanded'}
LAYOUTS = {0x600000003000: 'compact', 0x600000009000: 'large', 0x600000021000: 'expanded'}
MAX_LINE = 2048
# Eight ordinary tasks plus one result with at most 128 hex records.
MAX_LOG = 256 * 1024 + (MAX_RESULT // RESULT_CHUNK + 1) * MAX_LINE


def digest_arg(value):
    require(re.fullmatch('[0-9a-f]{64}', value), 'expected 64 lowercase hex digits')
    return value


def destination(path, inputs):
    require(not path.is_symlink() and (not path.exists() or path.is_file()),
            'expected a regular output file')
    for item in inputs:
        require(path.resolve() != item.resolve() and
                not (path.exists() and item.exists() and path.samefile(item)),
                'output would replace input')
    return path


def publish(path, data):
    # Only replace an earlier disk, transcript or file after writing the whole result.
    output = tempfile.NamedTemporaryFile(dir=path.parent, delete=False)
    try:
        with output:
            require(output.write(data) == len(data), 'short output write')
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


def program_profile(data):
    """Return startup, floating-point and output capacity from the exact ELF snapshot."""
    # Dimension's OS inspector fixes .symtab, .strtab and .shstrtab at
    # indices 5, 6 and 7. An ELF without a table cannot opt in.
    require(len(data) >= 64, 'missing ELF header')
    offset, = struct.unpack_from('<Q', data, 40)
    width, count, names = struct.unpack_from('<HHH', data, 58)
    if offset == count == names == 0:
        return False, False, 0
    require(data.startswith(b'\x7fELF\x02\x01\x01') and
            struct.unpack_from('<HH', data, 16) == (2, 62) and
            (width, count, names) == (64, 8, 7) and 64 <= offset <= len(data) - 8 * 64,
            'invalid ELF section table')

    def section(index, kind):
        name, tag, flags, _, start, size, link, _, _, stride = struct.unpack_from(
            '<IIQQQQIIQQ', data, offset + index * width)
        require(tag == kind and flags == 0 and start + size <= len(data),
                'invalid ELF table section')
        return data[start:start + size], name, link, stride

    sections, section_name, _, _ = section(names, 3)
    strings, string_name, _, _ = section(6, 3)
    symbols, symbol_name, link, stride = section(5, 2)
    require(sections.startswith(b'.shstrtab\0', section_name) and
            sections.startswith(b'.strtab\0', string_name) and
            sections.startswith(b'.symtab\0', symbol_name) and
            link == 6 and stride == 24 and len(symbols) % stride == 0 and
            symbols.startswith(bytes(24)) and strings.startswith(b'\0') and strings.endswith(b'\0'),
            'invalid ELF static symbol table')
    found = False
    writable = 0
    binding = None
    for name, info, visibility, index, value, size in struct.iter_unpack('<IBBHQQ', symbols):
        require(name < len(strings), 'invalid ELF symbol name')
        if strings.startswith(STARTUP_MARKER, name):
            # STB_GLOBAL, STT_NOTYPE, STV_DEFAULT and SHN_ABS.
            require(not found and (info, visibility, index, value, size) == (0x10, 0, 0xfff1, 1, 0),
                    'invalid ELF startup marker')
            found = True
        for marker, capacity in WRITABLE_MARKERS.items():
            if strings.startswith(marker, name):
                require(not writable and (info, visibility, index, value, size) == (0x10, 0, 0xfff1, 1, 0),
                        'invalid ELF writable marker')
                writable = capacity
        for marker, layout in BINDINGS.items():
            if strings.startswith(marker, name):
                require(binding is None and program_layout(data) == layout and
                        (info, visibility, index, size) == (0x10, 0, 0xfff1, 0) and value in (1, 2),
                        'invalid ELF layout or CPU marker')
                binding = value
    require(not writable or (found and binding is not None and program_layout(data) == 'expanded'),
            'writable marker requires expanded startup')
    return found, binding == 2, writable


def program_markers(data):
    return program_profile(data)[:2]


def has_startup(data):
    return program_markers(data)[0]


def uses_fp(programs):
    profiles = {program_markers(data)[1] for data in programs}
    require(len(profiles) == 1, 'expected one CPU profile per console session')
    return profiles.pop()


class LaunchOutput:
    """Hold one candidate result privately until the full session succeeds."""

    def __init__(self, index, name, path):
        self.index = index
        self.name = name
        self.path = path
        self.reset()

    def reset(self):
        self.writes = []
        self.result = None

    def check_destination(self, sources):
        destination(self.path, sources)
        require(self.path.parent.is_dir() and not any(p.is_symlink() for p in self.path.parents),
                'expected an output directory without symlinks')

    def collect(self, rows):
        # Called only after verify_task checks every write and task retirement.
        self.writes = [bytes.fromhex(row['hex']) for row in rows]
        return b''.join(w for w in self.writes if not w.startswith(OUTPUT_PREFIXES))

    def receive_result(self, row, read, recipient):
        """Read a single canonical ELF3 result, leaving the exit receipt for verify_task."""
        data = bytearray()
        while row.get('event') == 'kernel.console_loader.output':
            text = row.get('hex')
            require(isinstance(text, str) and 0 < len(text) <= 2 * RESULT_CHUNK and
                    len(text) % 2 == 0 and re.fullmatch('[0-9a-f]+', text), 'invalid result hex')
            require(len(data) < MAX_RESULT and len(data) % RESULT_CHUNK == 0,
                    'unexpected result chunk')
            check(row, 'kernel.console_loader.output', index=self.index, offset=len(data), hex=text)
            data.extend(bytes.fromhex(text))
            row = read()
        check(row, 'kernel.console_loader.output_ready', index=self.index, recipient=recipient.hex(),
              bytes=len(data), sha256=sha256(data).hexdigest())
        self.result = bytes(data)
        return read()

    def decode(self):
        if self.result is not None:
            return self.result
        positions = [i for i, w in enumerate(self.writes) if w.startswith(OUTPUT_PREFIXES)]
        require(positions, 'missing file output')
        first, last = positions[0], positions[-1]
        require(len(positions) == last - first + 1, 'interrupted file output')
        match = re.fullmatch(rb'DMO1=([0-9a-f]{4})', self.writes[last])
        require(match, 'invalid file output trailer')
        size = int(match[1], 16)
        require(size <= MAX_OUTPUT and last - first == (size + OUTPUT_CHUNK - 1) // OUTPUT_CHUNK,
                'invalid file output length')
        data = bytearray()
        for packet in self.writes[first:last]:
            require(packet.startswith(b'DMO1+'), 'invalid file output record')
            chunk = b64decode(packet[5:], validate=True)
            require(len(chunk) == min(OUTPUT_CHUNK, size - len(data)) and
                    b64encode(chunk) == packet[5:], 'invalid file output chunk')
            data.extend(chunk)
        return bytes(data)


class LaunchInputs:
    """Explicit arguments, environment and file snapshots for one occurrence."""

    def __init__(self, index=1):
        self.index = index
        self.output = None
        self.arguments = []
        self.environment = {}
        self.files = {}

    def add(self, option, items):
        require(option in ('--arg', '--env', '--file', '--input', '--output', '--stdout-file'), 'unknown launch option')
        value = next(items, None)
        require(value is not None and '\0' not in value, 'expected a launch option value')
        if option == '--arg':
            require(len(self.arguments) < 63, 'expected at most 63 additional arguments')
            self.arguments.append(os.fsencode(value))
        elif option == '--env':
            key, sep, _ = value.partition('=')
            require(sep and re.fullmatch('[A-Za-z_][A-Za-z0-9_]*', key), 'expected --env NAME=VALUE')
            require(key not in self.environment, 'duplicate environment name')
            require(len(self.environment) < 32, 'expected at most 32 environment entries')
            self.environment[key] = os.fsencode(value)
        else:
            name = b'input'
            if option in ('--file', '--output'):
                name = os.fsencode(value)
                require(1 <= len(name) <= 255 and name != b'input', 'invalid or reserved file name')
                value = next(items, None)
            require(value and '\0' not in value and not value.startswith('--'), 'expected a file path')
            if option in ('--output', '--stdout-file'):
                if option == '--stdout-file':
                    name = None
                require(self.output is None, 'expected at most one --output or --stdout-file')
                self.output = LaunchOutput(self.index, name, Path(value))
                return
            require(name not in self.files, 'duplicate file name')
            require(len(self.files) < 8, 'expected at most 8 files including input')
            self.files[name] = Path(value)

    def encode(self, program):
        startup, _, writable = program_profile(program)
        require(self.output is None or writable, 'file output requires a program linked with --writable or --writable-64k')
        if not (self.arguments or self.environment or self.files or self.output):
            return None
        if not startup:
            require(not self.arguments and not self.environment and list(self.files) == [b'input'],
                    'launch options require a program linked with --startup')
            return snapshot(self.files[b'input'], 0, 'input file')

        # Always frame input for an opted-in program. A binary input that
        # starts with DMS1 must still be delivered as ordinary file bytes.
        # No guest path accompanies a binary stdout grant.
        flags = 0 if not self.output else (1 if self.output.name is not None else 2)
        data = bytearray(struct.pack('<4sHHHH', b'DMS1', len(self.arguments),
                                     len(self.environment), len(self.files), flags))
        for value in (*self.arguments, *self.environment.values()):
            require(len(data) + len(value) + 1 <= MAX_INPUT, 'startup data exceeds 65536 bytes')
            data.extend(value + b'\0')
        for name, path in self.files.items():
            remaining = MAX_INPUT - len(data) - len(name) - 5
            require(remaining >= 0, 'startup data exceeds 65536 bytes')
            if self.output and name == self.output.name:
                remaining = min(remaining, writable)
            contents = snapshot(path, 0, 'input file', remaining)
            data.extend(name + b'\0' + struct.pack('<I', len(contents)) + contents)
        if flags == 1:
            require(len(data) + len(self.output.name) + 1 <= MAX_INPUT, 'startup data exceeds 65536 bytes')
            data.extend(self.output.name + b'\0')
        return bytes(data)


def exchange(read, send, programs, inputs=None, *, capture=None):
    """Send only on request, after checking the preceding boot or task."""
    if capture is not None:
        capture.reset()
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
    # Confirm the kernel's CPU commitment before sending even the task count.
    fp = uses_fp(programs)
    require(not fp or ready.get('cpu_profile') == 'x87_sse2',
            'expected an x87/SSE2 console loader')
    check(ready, 'kernel.console_loader.ready', transport='com1',
          approved=integer(ready, 'approved', 1, MAX_PROGRAMS),
          max_programs=MAX_PROGRAMS, max_file_bytes=capacity,
          **({'cpu_profile': 'x87_sse2'} if fp else {}))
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
        selected = capture is not None and index == capture.index
        direct = selected and program_profile(data)[2] == MAX_RESULT
        prefix = b'ELF1' if blob is None else b'ELF2'
        if direct:
            require(blob is not None and len(blob) >= 12, 'result requires a startup snapshot')
            prefix = b'ELF3'
        send(prefix + struct.pack('<I', len(data)) + data + b'END1')
        if blob is not None:
            # A trusted guest must confirm this particular approved ELF
            # before it receives even the first byte of the selected file.
            check(read(), 'kernel.console_loader.input_requested', index=index,
                  max_bytes=MAX_INPUT, recipient=recipient.hex(),
                  **({'max_output_bytes': MAX_RESULT} if direct else {}))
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
            if row.get('event') != 'kernel.console_vessel.write':
                break
            task.append(row)
        else:
            raise ValueError('too many console writes')
        if direct and row.get('event') in ('kernel.console_loader.output', 'kernel.console_loader.output_ready'):
            row = capture.receive_result(row, read, recipient)
        task.extend((row, read()))
        text, code = verify_task(task, rx_size, initial, layout=layouts[index - 1])
        if direct:
            require((capture.result is not None) == (code == 0), 'result does not match task status')
        elif selected:
            text = capture.collect(task[2:-2])
        output.extend(text)
        status = status or code
    check(read(), 'kernel.console_loader.passed', terminal=True)
    require(len(set(programs)) <= ready['approved'], 'more distinct programs than approvals')
    return bytes(output), status


def run_serial(stage, interact, expected_status, *, timeout=75, fp=False):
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

    # Match the OS eager CPU qualification model. The default AMD model
    # does not advertise the required x87 error pointer restoration.
    cpu = ['-cpu', 'qemu64,vendor=GenuineIntel'] if fp else []
    with host, uart, subprocess.Popen(
            [*QEMU, *cpu, '-chardev', f'socket,id=uart,fd={uart.fileno()}', '-serial', 'chardev:uart'],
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


def session(stage, programs, inputs=None, *, capture=None):
    def interact(receive, send):
        def read():
            row = receive()
            if row.get('event') == 'kernel.ny_vessel.failed':
                reason = row.get('reason')
                require(isinstance(reason, str) and re.fullmatch('[a-z0-9_]+', reason),
                        'invalid guest failure')
                raise ValueError(f'kernel refused session ({reason})')
            return row

        return exchange(read, send, programs, inputs, capture=capture)

    # A full expanded batch can move 2.5 MiB over an emulated COM1.
    # Charge only locally selected bytes, once. No receipt resets the clock.
    payload = sum(map(len, programs)) + sum(len(blob) for blob in inputs or () if blob)
    if capture and program_profile(programs[capture.index - 1])[2] == MAX_RESULT:
        payload += (MAX_RESULT // RESULT_CHUNK + 1) * MAX_LINE
    timeout = max(75, 30 + (payload + 8191) // 8192)
    return run_serial(stage, interact, 33, timeout=timeout, fp=uses_fp(programs))


def launch(args):
    transcript = None
    if len(args) >= 2 and args[0] == '--transcript':
        transcript = Path(args[1])
        args = args[2:]
    require(len(args) >= 4 and args[0] == '--sha256',
            'expected --sha256 HEX DISK.img followed by 1..8 [OPTIONS] PROGRAM.elf groups')
    digest = digest_arg(args[1])
    disk = Path(args[2])
    files, inputs = [], []
    items = iter(args[3:])
    for item in items:
        require(len(files) < MAX_PROGRAMS, 'expected 1..8 programs')
        options = LaunchInputs(len(files) + 1)
        while item.startswith('--'):
            options.add(item, items)
            item = next(items, None)
            require(item, 'expected a program path')
        files.append(Path(item))
        inputs.append(options)
    outputs = [group.output for group in inputs if group.output]
    require(len(outputs) <= 1, 'expected at most one --output or --stdout-file')
    capture = outputs[0] if outputs else None
    sources = [disk, *files, *(p for group in inputs for p in group.files.values())]
    if transcript is not None:
        destination(transcript, sources)
        sources.append(transcript)
    if capture:
        capture.check_destination(sources)
    with tempfile.TemporaryDirectory(prefix='dimension-launch-') as directory:
        stage = Path(directory)
        stage_disk(stage, disk, digest)
        programs = [snapshot(path, 4097, 'ELF', MAX_EXPANDED_FILE) for path in files]
        for program in programs:
            program_layout(program)
        data = [group.encode(program) for group, program in zip(inputs, programs)]
        result, log = session(stage, programs, data, capture=capture)
    # A task can emit a complete file and fail afterwards. Wait for every
    # exit, the terminal receipt, serial EOF and the expected QEMU status.
    contents = None
    if capture and result[1] == 0:
        contents = capture.decode()
        capture.check_destination(sources)
    if transcript is not None:
        publish(transcript, log)
    if contents is not None:
        publish(capture.path, contents)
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
