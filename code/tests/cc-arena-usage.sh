#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-arena-usage.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/arena usage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/arena-usage
strict=(-std=c23 -Os -Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" -c "$src/holes.c" -o "$stage/holes.o"
link=(./dimension vessel-link --main-void "$stage/holes.o")
"${link[@]}" -o "$stage/plain.elf"
"${link[@]}" --arena-usage -o "$stage/compact.elf"
./dimension cc --make --arena-usage --large "$stage/holes.o" -o "$stage/large.elf"
"${link[@]}" --expanded --arena-usage -o "$stage/expanded.elf"
./dimension cc --make --expanded --arena-usage "${strict[@]}" "$src/termination.c" -o "$stage/ny.elf"
nm -P "$stage/ny.elf" > "$stage/names"
if grep -Eq '^(malloc|__wrap_nyrt_heap_init) ' "$stage/names"; then
    echo 'The Ny-only probe pulled in the C allocator.' >&2
    exit 1
fi
cp "$stage/compact.elf" "$stage/saved"
refuse() {
    local diagnostic=$1
    shift
    if "$@" > "$stage/error" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    grep -Fq -- "$diagnostic" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/compact.elf" "$stage/saved"
}
refuse 'duplicate --arena-usage' "${link[@]}" --arena-usage --arena-usage -o "$stage/compact.elf"
refuse 'duplicate --arena-usage' ./dimension cc --make --arena-usage --arena-usage \
    "$stage/holes.o" -o "$stage/compact.elf"
refuse 'compile one source without link options' ./dimension cc --make --arena-usage \
    -c "$src/holes.c" -o "$stage/bad.o"
for name in nyrt_heap_used __wrap_anomalous_main; do
    printf '.globl %s\n.set %s,1\n.section .note.GNU-stack,"",@progbits\n' "$name" "$name" |
        as --64 -o "$stage/override.o"
    refuse 'reserved arena measurement function' "${link[@]}" --arena-usage \
        "$stage/override.o" -o "$stage/compact.elf"
done
approvals=()
for file in "$stage"/{plain,compact,large,expanded,ny}.elf; do
    nm -u "$file" > "$stage/imports"
    test ! -s "$stage/imports"
    approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
done
echo 'Linked all three arena layouts and an independent Ny-only allocation probe.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -B - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
launch = ['./dimension', 'vessel-launch']
disk = ['--sha256', pin, stage / 'disk.img']


def task(mode):
    if len(mode) != 1:
        return [stage / f'{mode}.elf']
    path = stage / mode
    path.write_text(mode)
    return ['--input', path, stage / 'ny.elf']


def check(label, cases):
    log = stage / f'{label}.jsonl'
    command = launch + ['--transcript', log] + disk
    expected = []
    for mode, code, writes, reserved in cases:
        command.extend(task(mode))
        if reserved is not None:
            writes = writes + [f'arena reserved = {reserved:06d} bytes\n'.encode()]
        expected.append((code, writes))
    result = subprocess.run(command, stdout=subprocess.PIPE)
    status = next((code & 255 for code, _ in expected if code), 0)
    if result.returncode != status or not log.is_file():
        raise SystemExit(f'Unexpected {label} launcher status {result.returncode}')
    actual, writes = [], []
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            writes.append(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            actual.append((row['code'], writes))
            writes = []
    if actual != expected or result.stdout != b''.join(line for _, lines in expected for line in lines):
        raise SystemExit(f'Unexpected {label} transcript {actual!r}, stdout {result.stdout!r}')


check('layouts', [('plain', 0, [], None), ('compact', 0, [], 2112), ('large', 0, [], 8256),
                  ('expanded', 0, [], 131136), ('f', 0, [], 262144), ('z', 0, [], 0)])
check('termination', [('e', -37, [b'normal\n'], 39), ('q', 42, [b'quick\n'], 51),
                      ('x', 65537, [], 17), ('a', 70, [b'C vessel aborted'], None),
                      ('r', 0, [b'normal\n'], 39), ('b', 0, [b'.'] * 14, 0)])
# The report itself needs the last console record. A refused session must
# not publish the preceding application writes as a successful transcript.
log = stage / 'overflow.jsonl'
result = subprocess.run(launch + ['--transcript', log] + disk + task('o'), capture_output=True)
if (result.returncode != 125 or result.stdout or log.exists()
        or b'console_vessel_write_limit' not in result.stderr):
    raise SystemExit(f'Unexpected full-console result {result!r}')
print('Verified arena cursors, exit handlers, abort, task reset and the final console record.')
PY
