#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/large layout.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
cc=(./dimension cc --make)
main=code/examples/count/main.cpp
counter=code/examples/count/counter.c
"${cc[@]}" "$main" "$counter" -o "$stage/compact.elf"
"${cc[@]}" --large "$main" "$counter" -o "$stage/large.elf"
./dimension cc -Wall -Wextra -Werror -pedantic-errors -c code/tests/large.c -o "$stage/test.o"
link=(./dimension vessel-link --main-void --large)
"${link[@]}" -o "$stage/test.elf" "$stage/test.o"
nm -P "$stage/test.elf" > "$stage/symbols"
grep -Eq '^anomalous_ny_vessel_arena_start [AB] 60000000b000 ' "$stage/symbols"
grep -Eq '^anomalous_ny_vessel_arena_end [AB] 60000000f000 ' "$stage/symbols"

# Failure to fit never upgrades a compact build or changes an old approval.
refuse() {
    if "$@" > "$stage/refused" 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
    test -s "$stage/refused"
    cmp "$stage/saved" "$stage/test.elf"
}
cp "$stage/test.elf" "$stage/saved"
refuse ./dimension vessel-link --main-void -o "$stage/test.elf" "$stage/test.o"
grep -q 'state exceeds' "$stage/refused"
refuse "${link[@]}" --large -o "$stage/test.elf" "$stage/test.o"
refuse "${cc[@]}" --large -c code/tests/large.c -o "$stage/no.o"
# An application cannot switch the layout by defining the binding marker.
printf '.globl anomalous_ny_vessel_large\n.set anomalous_ny_vessel_large, 1\n.section .note.GNU-stack,"",@progbits\n' |
    as --64 -o "$stage/marker.o"
refuse ./dimension vessel-link --main-void -o "$stage/test.elf" "$stage/test.o" "$stage/marker.o"
grep -q 'unexpected large layout marker' "$stage/refused"
for declaration in 'char extra[8192]' 'const char extra[32768] = { 1 }' 'int data[2048] = { 1 }'; do
    printf '%s;\n' "$declaration" | ./dimension cc -c - -o "$stage/extra.o"
    refuse "${link[@]}" -o "$stage/test.elf" "$stage/test.o" "$stage/extra.o"
done
echo 'Compact and large links, section limits and previous output preservation passed.'

if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
digest() { sha256sum < "$1" | cut -c1-64; }
refuse ./dimension vessel-run --sha256 "$(digest "$stage/test.elf")" "$stage/test.elf"
grep -q 'require the post-boot loader' "$stage/refused"
args=()
for f in "$stage"/{compact,large,test}.elf; do args+=(--sha256 "$(digest "$f")" "$f"); done
disk="$stage/mixed.img"
pin=$(./dimension vessel-loader -o "$disk" "${args[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -B -c 'import sys; sys.stdout.buffer.write(b"".join(bytes([n])*16384 for n in b"ABCD"))' > "$stage/full"
printf 'one two\nthree\n' > "$stage/message"
: > "$stage/empty"
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$disk" \
    --input "$stage/message" "$stage/compact.elf" \
    --input "$stage/full" "$stage/test.elf" \
    --input "$stage/message" "$stage/large.elf" \
    "$stage/test.elf" --input "$stage/empty" "$stage/test.elf" \
    --input "$stage/message" "$stage/compact.elf" > "$stage/out"
cat > "$stage/expected" <<'TEXT'
2 lines, 3 words, 14 bytes
16 KiB arena, 4 blocks
2 lines, 3 words, 14 bytes
16 KiB arena, 0 blocks
16 KiB arena, 0 blocks
2 lines, 3 words, 14 bytes
TEXT
cmp "$stage/expected" "$stage/out"
echo 'Mixed boot passed with a full arena, fresh BSS and full, absent and empty input.'
