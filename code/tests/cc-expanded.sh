#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-expanded.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/expanded layout.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG

# Generate the calibration data once. Check the C result independently
# using sorted ranks, including the highest bin on the final input page.
python3 -B - "$stage" <<'PY'
from bisect import bisect_right
from math import isqrt
from pathlib import Path
from struct import pack
import sys

stage = Path(sys.argv[1])
white = 61440
curve = [isqrt(i * 65536 // white) for i in range(white)]
with (stage / 'curve.inc').open('w') as out:
    for i in range(0, white, 32):
        print(*curve[i:i+32], sep=',', end=',\n', file=out)
pixels = [(i * 40503) % 65536 for i in range(32768)]
pixels[-3:] = [white - 1, white, 65535]
raw = pack('<32768H', *pixels)
(stage / 'full').write_bytes(raw)
(stage / 'truncated').write_bytes(raw[:-1])
(stage / 'empty').write_bytes(b'')
pixels.sort()
mapped = [255 if p >= white else (curve[p] + 255 * bisect_right(pixels, p) // len(pixels)) // 2
          for p in pixels]
(stage / 'oracle').write_text(f'{len(pixels)} samples, median {pixels[len(pixels)//2]}, '
                              f'mean {sum(mapped)//len(pixels)}, sum {sum(mapped)}\n')
PY

src=code/tests/expanded/histogram.c
strict=(-Os -Wall -Wextra -Werror -pedantic-errors -I "$stage")
./dimension cc --host "${strict[@]}" "$src" -o "$stage/reference"
"$stage/reference" < "$stage/full" | cmp - "$stage/oracle"
./dimension cc "${strict[@]}" -g -c "$src" -o "$stage/histogram.o"
app=$stage/expanded.elf
./dimension cc --make --expanded "$stage/histogram.o" -o "$app"
nm -P "$app" > "$stage/symbols"
grep -Eq '^anomalous_ny_vessel_expanded A 1( |$)' "$stage/symbols"
grep -Eq '^anomalous_ny_vessel_arena_start [AB] 6000000c1000 ' "$stage/symbols"
grep -Eq '^anomalous_ny_vessel_arena_end [AB] 600000101000 ' "$stage/symbols"
size=$(stat -c %s "$app")
(( size > 65536 && size <= 262144 ))
cp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    if "$@" > "$stage/error" 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
    test -s "$stage/error"
    cmp "$stage/saved" "$app"
    cmp "$stage/saved.debug" "$app.debug"
}
link=(./dimension vessel-link --main-void -o "$app" "$stage/histogram.o")
refuse "${link[@]}" --large
# A program cannot move the compact binding's arena by supplying a marker.
printf '.globl anomalous_ny_vessel_expanded\n.set anomalous_ny_vessel_expanded,1\n.section .note.GNU-stack,"",@progbits\n' |
    as --64 -o "$stage/marker.o"
refuse "${link[@]}" "$stage/marker.o"
grep -q 'unexpected expanded layout marker' "$stage/error"
refuse "${link[@]}" --expanded --large
refuse "${link[@]}" --expanded --expanded
refuse ./dimension cc --make --large --expanded "$stage/histogram.o" -o "$app"
refuse ./dimension cc --make --expanded -c "$src" -I "$stage" -o "$stage/no.o"
printf 'char extra[655360];\n' | ./dimension cc -c - -o "$stage/extra.o"
refuse "${link[@]}" --expanded "$stage/extra.o"
grep -q 'state exceeds' "$stage/error"
printf 'const char extra[131072] = { 1 };\n' | ./dimension cc -c - -o "$stage/extra.o"
refuse "${link[@]}" --expanded "$stage/extra.o"
grep -q 'RX exceeds' "$stage/error"
# A symbol table can exceed the transfer budget without growing either LOAD.
python3 -B - <<'PY' | as --64 -o "$stage/symbols.o"
for index in range(6000):
    print(f'.globl dimension_symbol_{index}\n.set dimension_symbol_{index}, {index}')
print('.section .note.GNU-stack,"",@progbits')
PY
refuse "${link[@]}" --expanded "$stage/symbols.o"
grep -Fq '262144-byte loader limit' "$stage/error"
./dimension cc -c code/examples/hello.c -o "$stage/hello.o"
refuse ./dimension vessel-link --main-void --large -o "$app" "$stage/hello.o" "$stage/symbols.o"
grep -Fq '65536-byte loader limit' "$stage/error"
echo 'Expanded histogram exceeded 64 KiB and rejected oversized links without replacing either output.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"

count=(code/examples/count/main.cpp code/examples/count/counter.c)
./dimension cc --make "${count[@]}" -o "$stage/compact.elf"
./dimension cc --make --large "${count[@]}" -o "$stage/large.elf"
approvals=()
for file in "$stage"/{compact,large,expanded}.elf; do
    approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
done
disk=$stage/mixed.img
pin=$(./dimension vessel-loader -o "$disk" "${approvals[@]}")
unset ANOMALOUS_ROOT NIL_SDK NILCC
# An expanded catalog increases the ELF transfer limit only.
cp "$stage/full" "$stage/oversized"
printf x >> "$stage/oversized"
refuse ./dimension vessel-launch --sha256 "$pin" "$disk" --input "$stage/oversized" "$app"
grep -Fq 'input file of 0..65536 bytes' "$stage/error"
printf 'one two\nthree\n' > "$stage/message"
tasks=()
for test in compact full truncated full large empty absent full; do
    code=0
    if [[ $test == compact || $test == large ]]; then
        tasks+=(--input "$stage/message" "$stage/$test.elf")
        printf '2 lines, 3 words, 14 bytes\n' >> "$stage/expected"
    else
        input=/dev/null
        if [[ $test != absent ]]; then
            input=$stage/$test
            tasks+=(--input "$input")
        fi
        tasks+=("$app")
        "$stage/reference" < "$input" >> "$stage/expected" || code=$?
    fi
    echo "$code" >> "$stage/codes"
done
status=0
./dimension vessel-launch --transcript "$stage/boot.jsonl" --sha256 "$pin" "$disk" \
    "${tasks[@]}" > "$stage/actual" || status=$?
test "$status" = 2
cmp "$stage/expected" "$stage/actual"
python3 -B - "$stage" <<'PY'
import json
from pathlib import Path
import sys

stage = Path(sys.argv[1])
host = [int(code) for code in (stage / 'codes').read_text().splitlines()]
rows = [json.loads(line) for line in (stage / 'boot.jsonl').read_bytes().splitlines()]
guest = [row['code'] for row in rows if row['event'] == 'kernel.console_vessel.exited']
if host != [0, 0, 2, 0, 0, 0, 0, 0] or guest != host:
    raise SystemExit(f'Unexpected histogram exits, guest {guest}, host {host}')
PY
echo 'Eight mixed launches matched Linux, including the full image, truncated sample and recovery.'
