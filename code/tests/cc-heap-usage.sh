#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-heap-usage.sh [--link-only]' >&2
    exit 2
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/heap usage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/heap-usage
arena=code/tests/arena-usage
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
# Keep the arena cursor and requested-byte measurements on the same workload.
./dimension cc -std=c23 "${strict[@]}" -g -c "$arena/holes.c" -o "$stage/holes.o"
link=(./dimension vessel-link --main-void "$stage/holes.o")
app=$stage/compact.elf
"${link[@]}" -o "$stage/plain.elf"
"${link[@]}" --heap-usage -o "$app"
./dimension cc --make --heap-usage --large "$stage/holes.o" -o "$stage/large.elf"
"${link[@]}" --expanded --heap-usage --arena-usage -o "$stage/expanded.elf"
./dimension cc --make --expanded --heap-usage -std=c23 "${strict[@]}" "$arena/termination.c" -o "$stage/ny.elf"
./dimension cc --make --expanded --heap-usage -std=c23 "${strict[@]}" "$src/resize.c" -o "$stage/resize.elf"
./dimension c++ --make --expanded --arena-usage --stack-usage 0xa5 --heap-usage \
    -std=c++23 "${strict[@]}" "$src/lifetime.cpp" -o "$stage/lifetime.elf"

nm -P "$stage/plain.elf" > "$stage/names"
if grep -Eq '^(live_bytes|peak_bytes|__dimension_heap_usage|__wrap_anomalous_main) ' "$stage/names"; then
    echo 'The plain program retained heap instrumentation.' >&2
    exit 1
fi
nm -P "$stage/ny.elf" > "$stage/names"
if grep -Eq '^(malloc|slots|__wrap_nyrt_(heap_init|context_end)) ' "$stage/names"; then
    echo 'The Ny-only program pulled in the C allocator.' >&2
    exit 1
fi
cp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    local diagnostic=$1
    shift
    if "$@" > "$stage/error" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    grep -Fq -- "$diagnostic" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$app" "$stage/saved"
    cmp "$app.debug" "$stage/saved.debug"
}
refuse 'duplicate --heap-usage' "${link[@]}" --heap-usage --heap-usage -o "$app"
refuse 'duplicate --heap-usage' ./dimension cc --make --heap-usage --heap-usage "$stage/holes.o" -o "$app"
refuse 'compile one source without link options' ./dimension cc --make --heap-usage -c "$arena/holes.c" -o "$app"
for name in __dimension_heap_usage __wrap_anomalous_main; do
    printf '.globl %s\n.set %s,1\n.section .note.GNU-stack,"",@progbits\n' "$name" "$name" |
        as --64 -o "$stage/override.o"
    refuse 'reserved heap measurement function' "${link[@]}" --heap-usage "$stage/override.o" -o "$app"
done
approvals=()
for file in "$stage"/{plain,compact,large,expanded,ny,resize,lifetime}.elf; do
    nm -u "$file" > "$stage/imports"
    test ! -s "$stage/imports"
    if [[ $file != "$stage/plain.elf" ]]; then
        nm -P "$file" > "$stage/names"
        grep -Eq '^__dimension_heap_usage T ' "$stage/names"
    fi
    approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
done
echo 'Linked all three heap layouts. Invalid flags and reserved definitions preserved the ELF and debug file.'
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
launch = ['./dimension', 'vessel-launch']
disk = ['--sha256', pin, stage / 'disk.img']


def task(program, mode):
    elf = stage / f'{program}.elf'
    if mode is None:
        return [elf]
    path = stage / mode
    path.write_text(mode)
    return ['--input', path, elf]


def heap(live, peak):
    return f'heap live = {live:06d} bytes, peak = {peak:06d} bytes\n'.encode()


def arena(reserved):
    return f'arena reserved = {reserved:06d} bytes\n'.encode()


def check(label, cases):
    log = stage / f'{label}.jsonl'
    command = launch + ['--transcript', log] + disk
    for program, mode, _, _ in cases:
        command.extend(task(program, mode))
    result = subprocess.run(command, stdout=subprocess.PIPE)
    status = next((code & 255 for _, _, code, _ in cases if code), 0)
    if result.returncode != status or not log.is_file():
        raise SystemExit(f'Unexpected {label} launcher status {result.returncode}')
    runs, writes = [], []
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            writes.append(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            runs.append((row['code'], writes))
            writes = []
    if writes or len(runs) != len(cases) or result.stdout != b''.join(w for _, lines in runs for w in lines):
        raise SystemExit(f'Incomplete {label} transcript or unexpected stdout {result.stdout!r}')
    for (program, mode, code, expected), (actual, lines) in zip(cases, runs):
        if program == 'lifetime' and mode != 'a':
            match = lines and re.fullmatch(rb'stack write depth >= ([0-9]{5}) bytes\n', lines[-1])
            if not match or not 0 < int(match[1]) <= 65536:
                raise SystemExit(f'Expected a final stack report for {mode}: {lines!r}')
            lines = lines[:-1]
        if actual != code or lines != expected:
            raise SystemExit(f'Unexpected {program} {mode} result: {actual} {lines!r}, expected {code} {expected!r}')


# The original 33 bytes and the two blocks reusing the hole are never
# live together. Each layout keeps the second request (half + 1) live.
check('layouts', [
    ('plain', None, 0, []),
    ('compact', None, 0, [heap(0, 2048 + 34)]),
    ('large', None, 0, [heap(0, 8192 + 34)]),
    ('expanded', None, 0, [heap(0, 131072 + 34), arena(131136)]),
    ('ny', 'f', 0, [heap(0, 0)]),
    ('ny', 'b', 0, [b'.'] * 14 + [heap(0, 0)]),
])
check('resize', [('resize', mode, 0, [heap(live, peak)]) for mode, live, peak in [
    ('s', 6, 15), ('g', 31, 65), ('h', 64, 65), ('m', 49, 17 + 7 + 49),
    ('z', 2, 4), ('p', 21, 128 + 21), ('t', 262144, 262144), ('f', 17, 17),
]])
start = [b'init\n', b'main\n']
normal = start + [b'normal\n', b'destroy\n', heap(41, 17 + 41), arena(80)]
check('teardown', [
    ('lifetime', 'e', -37, normal),
    ('lifetime', 'q', 42, start + [b'quick\n', heap(70, 70), arena(96)]),
    ('lifetime', 'x', 65537, start + [heap(17, 20), arena(48)]),
    ('lifetime', 'a', 70, start + [b'C vessel aborted']),
    ('lifetime', 'r', 0, normal),
])
# Fifteen application writes leave no room for the diagnostic. A rejected
# launch must not publish a partial transcript or successful stdout.
log = stage / 'overflow.jsonl'
result = subprocess.run(launch + ['--transcript', log] + disk + task('ny', 'o'), capture_output=True)
if (result.returncode != 125 or result.stdout or log.exists()
        or b'console_vessel_write_limit' not in result.stderr):
    raise SystemExit(f'Unexpected full-console result {result!r}')
print('Verified requested bytes, realloc peaks, Ny isolation, C++ teardown and heap/arena/stack report order.')
PY
