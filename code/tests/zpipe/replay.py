# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Compare a streaming compression round trip and the output boundary."""

import json
from pathlib import Path
import random
import re
import subprocess
import sys
import zlib


def replay(stage, pin, *, heap_usage=False):
    rng = random.Random(2027)
    # Cross multiple 16 KiB zpipe buffers on both input and output. Leave
    # room for the launch envelope when the uncompressed data goes in.
    block = bytes(range(256))
    raw = bytes(rng.getrandbits(8) for _ in range(24576)) + block * 159
    packed = subprocess.run([stage / 'host'], input=raw, capture_output=True, check=True)
    if packed.stderr or not 16384 < len(packed.stdout) < len(raw) or zlib.decompress(packed.stdout) != raw:
        raise SystemExit('Unexpected Linux compression result')
    full = raw + block
    if len(full) != 65536:
        raise SystemExit('Expected a 64 KiB boundary case')
    boundary = zlib.compress(full)
    overflow = zlib.compress(full + b'!')
    # The last byte is missing after Linux has already emitted all the
    # decoded bytes. The guest must discard that partial transaction.
    truncated = packed.stdout[:-1]
    invalid = b'zpipe: invalid or incomplete deflate data\n'
    for data, code, output, diagnostic in [
        (packed.stdout, 0, raw, b''), (boundary, 0, full, b''),
        (overflow, 0, full + b'!', b''), (truncated, -3, raw, invalid),
    ]:
        ref = subprocess.run([stage / 'host', '-d'], input=data, capture_output=True)
        if (ref.returncode, ref.stdout, ref.stderr) != (code & 255, output, diagnostic):
            raise SystemExit('Linux zpipe disagreed with the expected stream or diagnostic')
    print(f'Linux zpipe compressed {len(raw)} to {len(packed.stdout)} bytes and matched Python zlib.')
    if not pin:
        return

    def run(name, source, destination, code, expected, diagnostic=b''):
        previous = destination.read_bytes() if destination.exists() else None
        trace = stage / f'{name}.jsonl'
        args = [] if name == 'compress' else ['--arg', '-d']
        proc = subprocess.run([
            './dimension', 'vessel-launch', '--transcript', trace, '--sha256', pin, stage / 'disk.img',
            '--input', source, '--stdout-file', destination, *args, stage / 'zpipe.elf',
        ], capture_output=True)
        if proc.returncode != (code & 255) or proc.stderr:
            raise SystemExit(f'{name} expected {code}, got {proc.returncode} {proc.stderr!r}')
        rows = map(json.loads, trace.read_bytes().splitlines())
        codes = [row['code'] for row in rows if row['event'] == 'kernel.console_vessel.exited']
        pattern = re.escape(diagnostic)
        if heap_usage:
            pattern += rb'heap live = 000000 bytes, peak = (?P<peak>[0-9]{6}) bytes\n'
        pattern += rb'arena reserved = (?P<reserved>[0-9]{6}) bytes\n'
        report = re.fullmatch(pattern, proc.stdout)
        if codes != [code] or not report or not 0 < int(report['reserved']) <= 262144:
            raise SystemExit(f'{name} unexpected task status or output {codes} {proc.stdout!r}')
        reserved = int(report['reserved'])
        usage = f'{reserved} reserved arena bytes'
        if heap_usage:
            # Pinned x86-64 zlib with MAX_MEM_LEVEL=7. Deflate holds state,
            # window, previous links, hash heads and pending buffer together.
            # Inflate holds state plus the 32 KiB window on every path here.
            # Its final eight bytes of slot padding must not count as payload.
            expected_peak = (5968 + 65536 + 65536 + 32768 + 32768
                             if name == 'compress' else 7160 + 32768)
            peak = int(report['peak'])
            if not 0 < peak <= reserved or peak != expected_peak:
                raise SystemExit(f'{name} expected peak {expected_peak}, got {proc.stdout!r}')
            usage = f'0 live, {peak} peak and {usage}'
        if destination.read_bytes() != (previous if code else expected):
            raise SystemExit(f'{name} changed a failed destination or produced different bytes')
        print(f'{name} passed with status {code} and {usage}.', flush=True)

    source, result, restored = stage / 'raw', stage / 'compressed', stage / 'restored'
    source.write_bytes(raw)
    run('compress', source, result, 0, packed.stdout)
    # Feed the preceding guest result directly into the next boot.
    run('decompress', result, restored, 0, raw)
    source.write_bytes(boundary)
    run('boundary', source, restored, 0, full)
    source.write_bytes(overflow)
    run('overflow', source, restored, -1, None, b'zpipe: error writing stdout\n')
    source.write_bytes(truncated)
    run('truncated', source, restored, -3, None, invalid)
    print('The 64 KiB result survived a one-byte overflow and a truncated stream.')


if __name__ == '__main__':
    if len(sys.argv) < 3 or sys.argv[3:] not in ([], ['--heap-usage']):
        raise SystemExit('Usage: replay.py STAGE PIN [--heap-usage]')
    replay(Path(sys.argv[1]), sys.argv[2], heap_usage=len(sys.argv) == 4)
