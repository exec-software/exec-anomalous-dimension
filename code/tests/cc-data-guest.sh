#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/static data.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
profile=()
if [[ ${ANOMALOUS_TEST_GXX:-} == 1 || -n ${ANOMALOUS_GXX_INCLUDE:-}${ANOMALOUS_GXX_CONFIG:-} ]]; then
    profile=(--libstdc++)
    strict+=(-DTEST_CXX_ATOMICS)
fi
c=code/tests/data/state.c
cpp=code/tests/data/main.cpp

# The large initialization crosses a page. Exercise the plain sections
# from a mixed compile and the split sections of an archive member.
small=$stage/compact.elf
large=$stage/large.elf
./dimension c++ --make "${profile[@]}" "${strict[@]}" --main data "$c" "$cpp" -o "$small"
split=("${strict[@]}" -g -ffunction-sections -fdata-sections)
./dimension cc "${split[@]}" -DLARGE_TABLE -c "$c" -o "$stage/state.o"
./dimension c++ "${profile[@]}" "${split[@]}" -c "$cpp" -o "$stage/main.o"
ar rcs "$stage/state.a" "$stage/state.o"
link=(./dimension vessel-link --main data "$stage/main.o" "$stage/state.a")
"${link[@]}" --large -o "$large"
objcopy --remove-section='.debug_*' "$large.debug" "$stage/stripped.elf"
cmp "$large" "$stage/stripped.elf"

# A failed compact link must preserve both files from the approved build.
cp "$large.debug" "$stage/saved.debug"
if "${link[@]}" -o "$large" > "$stage/error" 2>&1; then
    echo 'A full page of initialized state unexpectedly fit a compact launch.' >&2
    exit 1
fi
test -s "$stage/error"
cmp "$large" "$stage/stripped.elf"
cmp "$large.debug" "$stage/saved.debug"

for elf in "$small" "$large"; do
    # Preserve the console ABI. Only RX carries file bytes, and RW is
    # non-executable and zero-filled on admission.
    readelf -lW "$elf" | awk '
        $1 == "LOAD" {
            ++n
            if (n == 1 && ($7 != "R" || $8 != "E" || $5 != $6)) bad = 1
            if (n == 2 && ($7 != "RW" || $5 !~ /^0x0+$/)) bad = 1
        }
        END { exit (n != 2 || bad) }'
    readelf -SW "$elf" > "$stage/sections"
    grep -q '^There are 8 section headers' "$stage/sections"
    grep -Eq '[.]bss +NOBITS ' "$stage/sections"
done
echo 'Initialized data preserved both load maps and the debug companion.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
digest() { sha256sum < "$1" | cut -c1-64; }
disk="$stage/data.img"
pin=$(./dimension vessel-loader -o "$disk" \
    --sha256 "$(digest "$small")" "$small" --sha256 "$(digest "$large")" "$large")
tasks=()
for layout in compact large; do
    flags=()
    if [[ $layout == large ]]; then flags=(-DLARGE_TABLE); fi
    ./dimension cc --host "${strict[@]}" "${flags[@]}" -c "$c" -o "$stage/host.o"
    ./dimension c++ --host "${strict[@]}" "$cpp" "$stage/host.o" -o "$stage/reference"
    for ch in A '!' '' Z; do
        input=/dev/null
        if [[ -n $ch ]]; then
            input="$stage/input-$ch"
            printf '%s' "$ch" > "$input"
            tasks+=(--input "$input")
        fi
        tasks+=("$stage/$layout.elf")
        status=0
        (exec -a data "$stage/reference") < "$input" >> "$stage/expected" || status=$?
        echo "$status" >> "$stage/codes"
    done
done

unset ANOMALOUS_ROOT NILCC NIL_SDK
status=0
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$disk" \
    "${tasks[@]}" > "$stage/actual" || status=$?
test "$status" = 29
cmp "$stage/expected" "$stage/actual"
python3 -B - "$stage" <<'PY'
import json
from pathlib import Path
import sys

stage = Path(sys.argv[1])
host = [int(value) for value in (stage / 'codes').read_text().splitlines()]
rows = map(json.loads, (stage / 'session.jsonl').read_bytes().splitlines())
guest = [row['code'] for row in rows if row['event'] == 'kernel.console_vessel.exited']
if guest != host or guest != [0, 29, 0, 0] * 2:
    raise SystemExit(f'Unexpected initialized data exits, guest {guest}, host {host}')
PY
echo 'C and C++ initialized globals matched Linux and reset across eight launches.'
