# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Compare complete A2E application exchanges on fresh Anomalous boots."""

import json
from pathlib import Path
import re
import subprocess
import sys


def replay(stage, pin, request, profile):
    reply = request.with_suffix('.out').read_bytes()
    code = int(request.with_suffix('.code').read_text())
    label = f'A2E request {request.stem}, {profile}'
    dest = stage / 'result'
    trace = stage / 'trace.jsonl'
    prior = b'previous result'
    dest.write_bytes(prior)
    guest = subprocess.run([
        './dimension', 'vessel-launch', '--transcript', trace, '--sha256', pin, stage / 'disk.img',
        '--input', request, '--stdout-file', dest, stage / f'{profile}.elf',
    ], capture_output=True)
    if guest.returncode != code or guest.stderr:
        raise SystemExit(f'{label} expected exit {code}, got {guest.returncode}, {guest.stderr!r}')
    events = map(json.loads, trace.read_bytes().splitlines())
    codes = [e['code'] for e in events if e['event'] == 'kernel.console_vessel.exited']
    if codes != [code] or dest.read_bytes() != (prior if code else reply):
        raise SystemExit(f'{label} differed from Linux or replaced the destination on error')
    if profile == 'plain':
        if guest.stdout:
            raise SystemExit(f'{label} unexpected console output {guest.stdout!r}')
        return
    match = re.fullmatch(rb'stack write depth >= ([0-9]{5}) bytes\n', guest.stdout)
    if not match or not 16 <= int(match[1]) <= 65536:
        raise SystemExit(f'{label} missing or invalid stack measurement {guest.stdout!r}')
    return int(match[1])


def main(stage, pin):
    requests = sorted((stage / 'requests').glob('*.in'))
    for request in requests:
        replay(stage, pin, request, 'plain')
    print(f'All {len(requests)} A2E exchanges matched Linux, including rejected requests.', flush=True)

    # Repeat the largest successful reply and both expensive limit paths.
    largest = max(requests, key=lambda r: r.with_suffix('.out').stat().st_size)
    selected = [largest] + [r for r in requests if r.read_bytes()[32:].startswith(
        (b'(a{1000}){1000}', b'^(a+)+$'))]
    if len(set(selected)) != 3 or largest.with_suffix('.out').stat().st_size != 1016:
        raise SystemExit('Missing A2E stack probes')
    depths = [replay(stage, pin, r, profile) for r in selected for profile in ('0xa5', '0x5a')]
    print(f'Six instrumented launches matched Linux. Stack writes reached at least {max(depths)} bytes.')


if __name__ == '__main__':
    main(Path(sys.argv[1]), sys.argv[2])
