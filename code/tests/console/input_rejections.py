# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Boot a verified disk for each independently malformed second transfer."""
from functools import partial
from pathlib import Path
import struct
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'kit'))
from vessel_loader import MAX_INPUT, digest_arg, exchange, run_serial, snapshot
from vessel_run import require, stage_disk

# The guest checks the 8-byte prefix, then the 36-byte recipient binding.
# Stop sending at the first rejected field so QEMU can close the UART with
# no unread input. Digest and trailer failures consume the entire frame.
# Each row names the bad field, frame, byte offset, send limit and diagnosis.
CASES = (
    ('unapproved ELF', b'ELF2', 8, None, 'console_loader_unapproved'),
    ('input magic', b'INP1', 0, 8, 'console_input_frame'),
    ('input length', b'INP1', 4, 8, 'console_input_length'),
    ('task index', b'INP1', 8, 44, 'console_input_recipient'),
    ('recipient hash', b'INP1', 13, 44, 'console_input_recipient'),
    ('input hash', b'INP1', 44, None, 'console_input_digest'),
    ('input bytes', b'INP1', 76, None, 'console_input_digest'),
    ('input trailer', b'INP1', -1, None, 'console_input_trailer'),
)


class FaultSent(Exception):
    """Stop the normal exchange exactly where the failure must occur."""


def exercise(elf, case, read, send):
    label, magic, offset, limit, reason = case
    entries = 0

    def receive():
        nonlocal entries
        row = read()
        if row.get('event') == 'kernel.ny_vessel.task.entered':
            entries += 1
        if row.get('event') == 'kernel.console_vessel.exited':
            require(row.get('code') == 0, 'first program must exit successfully without input')
        return row

    def inject(frame):
        if not frame.startswith(magic):
            send(frame)
            return
        bad = bytearray(frame[:limit])
        if reason == 'console_input_length':
            struct.pack_into('<I', bad, offset, MAX_INPUT + 1)
        else:
            bad[offset] ^= 1
        send(bad)
        raise FaultSent

    # The production verifier checks the first task through complete release
    # and the second request, including its recipient before any INP1 bytes.
    try:
        exchange(receive, inject, [elf, elf], [None, b'data\x00END1'])
    except FaultSent:
        require(entries == 1, f'{label}: expected exactly one user entry')
        failure = read()
        expected = dict(schema=1, level='fatal', event='kernel.ny_vessel.failed', reason=reason)
        require(failure == expected and type(failure['schema']) is int,
                f'{label}: expected {reason}, got {failure!r}')
    else:
        raise ValueError(f'{label}: missed the target frame')


def main(args):
    require(len(args) == 3, 'expected DISK.img SHA256 PROGRAM.elf')
    disk, pin, program = args
    elf = snapshot(Path(program), 4097, 'ELF')
    with tempfile.TemporaryDirectory(prefix='dimension-input-refusals-') as directory:
        stage = Path(directory)
        stage_disk(stage, Path(disk), digest_arg(pin))
        for case in CASES:
            run_serial(stage, partial(exercise, elf, case), 35)
            print(f'{case[0]} refused with {case[-1]}.')


if __name__ == '__main__':
    main(sys.argv[1:])
