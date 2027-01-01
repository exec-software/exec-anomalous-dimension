#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-stdout-file.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/stdout file.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
src=code/tests/writable/stdout.c
strict=(-std=c23 -Os -Wall -Wextra -Werror -pedantic-errors)
./dimension cc --host "${strict[@]}" "$src" -o "$stage/host"
app=$stage/report.elf
./dimension cc --make --startup --expanded --writable --main report "${strict[@]}" "$src" -o "$app"
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
fi
unset ANOMALOUS_ROOT NILCC NIL_SDK

python3 -B - "$stage" "$pin" <<'PY'
from hashlib import sha256
import json
from pathlib import Path
import struct
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
block = bytes(range(256)) * 4
line = bytes(ord('A') + i % 26 for i in range(1024))
binary = block + b'\0\xff' + block[:1] + b'HDR' + block[4:] + b'0' * 1019 + b'23' + line + b'\n'
images = {'binary': binary, 'empty': b''}
logs = {'binary': b'binary report\ndone\n', 'empty': b'no records\n'}
for mode, expected in images.items():
    reference = stage / mode
    with reference.open('wb') as out:
        host = subprocess.run([stage / 'host', mode], stdout=out, stderr=subprocess.PIPE)
    if host.returncode or host.stderr != logs[mode] or reference.read_bytes() != expected:
        raise SystemExit(f'Unexpected Linux {mode} output or exit {host.returncode}')
print('Linux redirected output matched the binary image, backpatch and empty file.')
if not pin:
    sys.exit(0)

app = stage / 'report.elf'
dest = stage / 'saved bytes'
previous = b'previous result'
trace = stage / 'trace.jsonl'
command = ['./dimension', 'vessel-launch', '--transcript', trace, '--sha256', pin, stage / 'disk.img']
console = ['--arg', 'console', app]
ordinary = b'console\nlog\n'


def run(mode, status, log, surround=False):
    dest.write_bytes(previous)
    args = ['--stdout-file', dest, '--arg', mode, app]
    expected_codes = [status]
    if surround:
        args = console + args + console
        expected_codes = [0, status, 0]
        log = ordinary + log + ordinary
    guest = subprocess.run(command + args, capture_output=True)
    if guest.returncode != (status & 255) or guest.stdout != log:
        raise SystemExit(f'Unexpected {mode} result, exit {guest.returncode}, {guest.stdout!r} {guest.stderr!r}')
    rows = list(map(json.loads, trace.read_bytes().splitlines()))
    codes = [r['code'] for r in rows if r['event'] == 'kernel.console_vessel.exited']
    if codes != expected_codes:
        raise SystemExit(f'Unexpected {mode} transcript exits {codes}')
    # The guest sees the redirection flag and argument, never a host path.
    payload = struct.pack('<4sHHHH', b'DMS1', 1, 0, 0, 2) + mode.encode() + b'\0'
    receipts = [r for r in rows if r['event'] == 'kernel.console_loader.input_ready']
    record = receipts[1 if surround else 0]
    if record['bytes'] != len(payload) or record['sha256'] != sha256(payload).hexdigest():
        raise SystemExit(f'Unexpected stdout launch frame for {mode}')
    if dest.read_bytes() != (previous if status else (stage / mode).read_bytes()):
        raise SystemExit(f'Unexpected host file after {mode}')


run('binary', 0, logs['binary'], surround=True)
run('empty', 0, logs['empty'])
run('overflow', 73, b'report too large\n')
run('wrapped', 256, b'failed\n')
print('Binary stdout matched Linux. Console output and diagnostics stayed separate.')
print('Overflow and the full task status 256 preserved the previous destination.')

# A redirected stream cannot carry a name, even if the host-side
# preflight is bypassed. The following launch uses the ordinary console.
sys.path.insert(0, 'code/kit')
from vessel_loader import session, stage_disk

bad = struct.pack('<4sHHHH', b'DMS1', 1, 0, 0, 2) + b'empty\0illegal\0'
good = struct.pack('<4sHHHH', b'DMS1', 1, 0, 0, 0) + b'console\0'
stage_disk(stage, stage / 'disk.img', pin)
result, transcript = session(stage, [app.read_bytes()] * 2, [bad, good])
codes = [r['code'] for r in map(json.loads, transcript.splitlines())
         if r['event'] == 'kernel.console_vessel.exited']
if codes != [126, 0] or result != (ordinary, 126):
    raise SystemExit(f'Unexpected stdout startup results {codes} and {result!r}')
print('A named stdout grant was rejected before main. The next launch used the console.')
PY
