#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-result.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/large result.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
src=code/tests/writable/result.c
strict=(-std=c23 -Os -Wall -Wextra -Werror -pedantic-errors)
./dimension cc --host "${strict[@]}" "$src" -o "$stage/host"
./dimension cc "${strict[@]}" -c "$src" -o "$stage/app.o"
app=$stage/result.elf
link=(./dimension vessel-link --main result -o "$app" "$stage/app.o")
"${link[@]}" --expanded --startup --writable-64k
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
nm -P "$app" > "$stage/names"
grep -Eq '^__dimension_writable_v2 A 1( |$)' "$stage/names"
cp "$app" "$stage/saved"
refuse() {
    if "${link[@]}" --writable-64k "$@" > "$stage/error" 2>&1; then
        echo "Unexpected writable link: $*" >&2
        exit 1
    fi
    grep -Eq 'requires --startup and --expanded|duplicate --writable|reserved writable marker' "$stage/error"
    cmp "$app" "$stage/saved"
}
refuse --expanded
refuse --large --startup
refuse --expanded --startup --writable
printf '.globl __dimension_writable_v2\n.set __dimension_writable_v2,1\n' | as --64 -o "$stage/marker.o"
refuse --expanded --startup "$stage/marker.o"
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a checkout with the ELF3 console loader}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
fi
unset ANOMALOUS_ROOT NIL_SDK NILCC

python3 -IB - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
block = bytes(range(256)) * 2
seed = stage / 'report'
original = block * 96
seed.write_bytes(original)
host = subprocess.run([stage / 'host', 'full'], capture_output=True, check=True)
if host.stdout != block * 128 or host.stderr != b'DMO1=0000' + b'DMO1+log\n' * 14:
    raise SystemExit('Unexpected Linux binary output or text diagnostics')
sizes = {'chunk': block, 'partial': block[:-1], 'empty': b''}
for mode, expected in sizes.items():
    ref = subprocess.run([stage / 'host', mode], capture_output=True, check=True)
    if ref.stdout != expected or ref.stderr:
        raise SystemExit(f'Unexpected {mode} Linux output')
subprocess.run([stage / 'host', 'update'], cwd=stage, check=True)
updated = seed.read_bytes()
if updated != original.ljust(65023, b'\0') + block + b'!':
    raise SystemExit('Unexpected Linux sparse update')
seed.write_bytes(original)
print('Linux produced two 65,536-byte results. Verified marker and link refusals.')
if not pin:
    sys.exit(0)

app = stage / 'result.elf'
dest, trace = stage / 'saved', stage / 'result.jsonl'
launch = ['./dimension', 'vessel-launch', '--transcript', trace, '--sha256', pin, stage / 'disk.img']
capture = ['--stdout-file', dest]


def run(mode, args, data, log=b'', *, later=False):
    dest.write_bytes(b'prior')
    trace.write_bytes(b'old log')
    command = launch + [app, '--arg', mode, *args, app]
    command.extend(['--arg', 'late', app] if later else [app])
    result = subprocess.run(command, capture_output=True)
    if result.returncode or result.stderr or result.stdout != b'plain\n' + log + (b'' if later else b'plain\n'):
        raise SystemExit(f'{mode} failed: {result!r}')
    rows = list(map(json.loads, trace.read_bytes().splitlines()))
    statuses = [e['code'] for e in rows if e['event'] == 'kernel.console_vessel.exited']
    transfers = [e for e in rows if e['event'] == 'kernel.console_loader.output_ready']
    if (statuses != [0, 0, 256 if later else 0] or len(transfers) != 1 or
            (transfers[0]['index'], transfers[0]['bytes']) != (2, len(data)) or
            dest.read_bytes() != (b'prior' if later else data)):
        raise SystemExit(f'{mode} changed the wrong file, task or launch')


run('full', capture, host.stdout, host.stderr)
run('update', ['--file', 'report', seed, '--output', 'report', dest], updated)
for mode, expected in sizes.items():
    run(mode, capture, expected)
run('full', capture, host.stdout, host.stderr, later=True)
trace.write_bytes(b'old log')
early = subprocess.run(launch + ['--arg', 'early', *capture, app], capture_output=True)
if (early.returncode != 125 or early.stdout or b'result does not match task status' not in early.stderr or
        dest.read_bytes() != b'prior' or trace.read_bytes() != b'old log' or seed.read_bytes() != original):
    raise SystemExit(f'Immediate exit unexpectedly completed the transfer: {early!r}')
print('Full, sparse, 512-byte, 511-byte and empty results matched Linux. Later failure and immediate exit preserved the host file.')
PY
