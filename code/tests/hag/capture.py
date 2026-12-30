# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Emit one little-endian render minor, PCI vendor and device, all uint16."""
import argparse
import os
from pathlib import Path
import re
import stat
import struct
import sys


def capture(node):
    match = re.fullmatch(r'renderD([1-9][0-9]{2})', node)
    if not match or not 128 <= int(match[1]) <= 191:
        raise ValueError('expected renderD128 through renderD191')
    # Keep both metadata reads relative to the same sysfs directory even
    # when the render node is removed or renumbered during capture.
    directory = os.open(Path('/sys/class/drm') / node / 'device', os.O_RDONLY | os.O_DIRECTORY)
    try:
        fields = [int(match[1])]
        for name in ('vendor', 'device'):
            with os.fdopen(os.open(name, os.O_RDONLY, dir_fd=directory), 'rb') as source:
                text = source.read(8)
            if not re.fullmatch(rb'0x[0-9a-fA-F]{4}\n?', text):
                raise ValueError(f'bad PCI {name} in {node}')
            fields.append(int(text, 16))
    finally:
        os.close(directory)
    return fields


def load(path):
    if not path.is_file():
        raise ValueError('expected a regular snapshot file')
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NONBLOCK), 'rb') as source:
        info = os.fstat(source.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_size != 6:
            raise ValueError('expected a six-byte snapshot file')
        return struct.unpack('<HHH', source.read(7))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--node', help='read two sysfs attributes for this render node')
    mode.add_argument('--snapshot', type=Path, help='validate and copy an existing record')
    args = parser.parse_args()
    try:
        if args.node is not None:
            minor, vendor, device = capture(args.node)
        elif args.snapshot is not None:
            minor, vendor, device = load(args.snapshot)
        else:
            minor, vendor, device = 137, 0x8086, 0x0123  # Hardware-independent fixture.
        if not 128 <= minor <= 191 or not 0 < vendor < 0xffff:
            raise ValueError('invalid render minor or PCI vendor')
        sys.stdout.buffer.write(struct.pack('<HHH', minor, vendor, device))
    except (OSError, ValueError, struct.error) as error:
        parser.error(str(error))
