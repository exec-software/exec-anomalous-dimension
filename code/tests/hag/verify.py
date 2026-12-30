# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Verify the exact HAG ELF, QEMU execution trace and both kernel outcomes."""
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import re
import struct
import subprocess
import sys

build = Path(sys.argv[1])
elf = build / 'hag-info.elf'
base = 0x600000001000


def require(condition, reason):
    if not condition:
        raise SystemExit(f'HAG verification failed: {reason}')


def check(record, **fields):
    for name, value in fields.items():
        require(record.get(name) == value and type(record.get(name)) is type(value),
                f'{record.get("event")} expected {name}={value!r}')


def transcript(name, events):
    rows = [json.loads(line) for line in (build / name).read_text().splitlines() if line.strip()]
    boot = ['boot.kernel.enter', 'kernel.fault_path.ready', 'boot.omen.accepted',
            'boot.memory.map', 'kernel.memory.ready', 'boot.display.ready', 'boot.ready']
    start = ['kernel.hag_info.ready', 'kernel.ny_vessel.task.entered']
    require([row['event'] for row in rows] == boot + start + events, f'{name} event order')
    for row in rows:
        check(row, schema=1, level='fatal' if row['event'].endswith('.failed') else 'info')
    ready, task = rows[len(boot):len(boot) + 2]
    check(ready, arch='x86_64', vector=243, entry=base, grant=5, image_bytes=len(rx),
          region_pages=1, operations=2)
    check(task, origin='user', run='hag_info', grant=5, mappings=3, code_permissions='user_rx',
          writable_permissions='user_rw_nx', stack_permissions='user_rw_nx', guards_absent=True)
    return rows[len(boot) + 2:]


# Compare the exact segment that the OS placed in its payload wrapper.
image = elf.read_bytes()
require(image[:7] == b'\x7fELF\x02\x01\x01' and struct.unpack_from('<H', image, 18)[0] == 62,
        'expected little-endian x86-64 ELF')
entry, table = struct.unpack_from('<QQ', image, 24)
require(entry == base and struct.unpack_from('<HH', image, 54) == (56, 2), 'ELF header')
code, data = [struct.unpack_from('<IIQQQQQQ', image, table + 56 * i) for i in range(2)]
require(code[:2] == (1, 5) and code[3] == base and 0 < code[5] == code[6] <= 8192, 'RX layout')
require(data[:2] == (1, 6) and data[3] == base + 8192 and data[5:7] == (0, 8192), 'RW layout')
rx = image[code[2]:code[2] + code[5]]
require(len(rx) == code[5] and rx == (build / 'ny-vessel/vessel_rx.bin').read_bytes(),
        'packaged code differs from linked program')
title = b'Hag Device Enumeration Tool v'
require(rx.count(title) == 1 and rx.replace(title, title[:-1] + b'X') ==
        (build / 'rejected.bin').read_bytes(), 'negative control differs in more than its title')
require(not subprocess.check_output(['nm', '-u', elf]), 'unresolved imports')
symbols = {name: int(value, 16) for name, kind, value, *_ in
           (line.split() for line in subprocess.check_output(['nm', '-P', elf], text=True).splitlines())
           if kind == 'T'}
trace = (build / 'hag.trace').read_text()
hits = Counter(int(address, 16) for address in re.findall(r'\[[0-9a-f]+/([0-9a-f]+)/', trace))
visits = {}
for name in ('anomalous_ny_vessel_entry', '__ny_entry', 'anomalous_main', 'main',
             'hagPlatformEnumerateDrmDevices', 'printf', 'anomalous_rite_console_write'):
    require(name in symbols, f'missing symbol {name}')
    visits[name] = hits[symbols[name]]
    expected = 4 if name in ('printf', 'anomalous_rite_console_write') else 1
    require(visits[name] == expected, f'unexpected execution count for {name}')

failure, = transcript('rejected.log', ['kernel.ny_vessel.failed'])
check(failure, reason='ny_vessel_console_body_invalid')
rows = transcript('accepted.log', ['kernel.hag_info.console.committed'] * 4 +
                  ['kernel.ny_vessel.exited', 'kernel.ny_vessel.released', 'kernel.hag_info.passed'])
for sequence, size in enumerate((35, 39, 27, 71), 1):
    check(rows[sequence - 1], sequence=sequence, status='ok', bytes=size, issued_by='c', exact=True)
check(rows[4], sequence=5, status='ok', run='hag_info', code=0, returned_from_ny=True)
check(rows[5], free_frames=rows[5]['initial_free_frames'], data_owned_frames=0,
      table_owned_frames=0, active_circles=0, active_tasks=0, active_mappings=0,
      channel_retired=True, region_wiped=True, transition_stack_wiped=True)
check(rows[6], runs=1, calls=5, commits=5, console_writes=4, console_bytes=172, terminal=True)
report = dict(boot_image_sha256=sha256((build / 'ny-vessel-test.img').read_bytes()).hexdigest(),
              elf_sha256=sha256(image).hexdigest(), rx_sha256=sha256(rx).hexdigest(),
              image_bytes=len(rx), trace_visits=visits, application_exit=rows[4]['code'],
              wrong_title_rejected=failure['reason'], result=rows[6])
(build / 'hag-info.json').write_text(json.dumps(report, indent=2) + '\n')
print(f'HAG Info ran as a user task with {len(rx)} RX bytes, committed 172 bytes and exited 0.')
print('A same-length title change was rejected at the first console write.')
