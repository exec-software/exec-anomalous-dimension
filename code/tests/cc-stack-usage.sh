#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-stack-usage.sh [--link-only]' >&2
    exit 2
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/stack usage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/stack-usage/probe.cpp
flags=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors)
./dimension c++ "${flags[@]}" -c "$src" -o "$stage/small.o"
./dimension vessel-link --main-void --stack-usage 0xa5 "$stage/small.o" -o "$stage/compact.elf"
./dimension c++ --make --stack-usage 0x5a --large "${flags[@]}" "$src" -o "$stage/large.elf"

# Change only the fill byte for the expanded application.
./dimension c++ "${flags[@]}" -DDEEP -g -c "$src" -o "$stage/deep.o"
app=$stage/a5.elf
link=(./dimension vessel-link --expanded --main-void "$stage/deep.o" -o "$app")
"${link[@]}" --stack-usage 0xa5
./dimension c++ --make --expanded --stack-usage 0x5a "$stage/deep.o" -o "$stage/5a.elf"
if cmp -s "$app" "$stage/5a.elf"; then echo 'Stack pattern had no effect on the ELF' >&2; exit 1; fi
cp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    if "${link[@]}" --stack-usage "$@" > "$stage/error" 2>&1; then
        echo "Unexpected stack pattern: $*" >&2
        exit 1
    fi
    grep -Fq 'expected one --stack-usage 0xa5 or --stack-usage 0x5a' "$stage/error"
    cmp "$app" "$stage/saved"
    cmp "$app.debug" "$stage/saved.debug"
}
refuse
refuse 0x00
refuse 0xA5
refuse 0xa5 --stack-usage 0x5a
approvals=()
for file in "$stage"/{compact,large,a5,5a}.elf; do
    nm -u "$file" > "$stage/imports"
    test ! -s "$stage/imports"
    nm -P "$file" > "$stage/names"
    grep -Eq '^__dimension_measured_entry [Tt] ' "$stage/names"
    approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
done
echo 'Instrumented all three stack layouts. Invalid fill patterns preserved the ELF and debug companion.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -B - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import re
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
# A normal return after abort must start with fresh state and a fresh stack.
cases = [('small', 17, 1536), ('i', 11, 12288), ('m', 65537, 20480),
         ('d', -37, 45056), ('c', 23, 32768), ('f', 70, None), ('r', 0, 0)]
depths = {}
for layout, pattern in [('compact', 'a5'), ('large', '5a')]:
    tasks = [stage / f'{layout}.elf']
    for mode, _, _ in cases[1:]:
        path = stage / mode
        path.write_text(mode)
        tasks.extend(['--input', path, stage / f'{pattern}.elf'])
    log = stage / f'{pattern}.jsonl'
    result = subprocess.run(['./dimension', 'vessel-launch', '--transcript', log, '--sha256', pin,
                             stage / 'disk.img', *tasks], stdout=subprocess.PIPE)
    if result.returncode != cases[0][1] or not log.is_file():
        raise SystemExit(f'Unexpected launcher status {result.returncode} for {pattern}')
    runs, writes = [], []
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            writes.append(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            runs.append((row['code'], writes))
            writes = []
    if len(runs) != len(cases) or result.stdout != b''.join(data for _, lines in runs for data in lines):
        raise SystemExit(f'Incomplete stack transcript for {pattern}')
    for (mode, status, minimum), (code, lines) in zip(cases, runs):
        expected = [b'small\n'] if mode == 'small' else [b'init\n', b'main\n', b'destroy\n']
        if mode == 'f':
            expected[-1] = b'C vessel aborted'
        if code != status or (lines if minimum is None else lines[:-1]) != expected:
            raise SystemExit(f'Unexpected output or status for {pattern} {mode}: {code} {lines!r}')
        if minimum is None:
            continue
        match = re.fullmatch(rb'stack write depth >= ([0-9]{5}) bytes\n', lines[-1])
        if not match:
            raise SystemExit(f'Missing separate stack report for {pattern} {mode}: {lines!r}')
        depth = int(match[1])
        # Identical writes leave the a5 fill untouched. The other fill must
        # reveal the full array. Keep every reading below the stack limit.
        if mode == 'c' and pattern == 'a5':
            minimum = 0
        limit = 4096 if mode == 'small' else minimum + 4096
        if not max(1, minimum) <= depth < limit:
            raise SystemExit(f'Unexpected stack depth {depth} for {pattern} {mode}')
        depths[pattern, mode] = depth
        print(f'{layout if mode == "small" else "expanded"} 0x{pattern} {mode}: {depth} bytes')
for mode in ('i', 'm', 'd'):
    if depths['a5', mode] != depths['5a', mode]:
        raise SystemExit(f'Fill changed a disjoint scratch write for {mode}')
print('Measured startup, main and teardown. Abort skipped the report and the next task started fresh.')
PY
