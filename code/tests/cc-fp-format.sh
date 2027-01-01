#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-fp-format.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/decimal output.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/fp-format
strict=(-std=c23 -Wall -Wextra -Werror -pedantic-errors)
# Isolate both guest implementations from Linux printf and discard the
# unrelated console entry points. Keep Linux's memset and strlen.
for profile in guest baseline; do
    cpu=()
    if [[ $profile == guest ]]; then cpu=(--x87-sse2); fi
    ./dimension cc "${cpu[@]}" "${strict[@]}" -Os -ffunction-sections -fdata-sections \
        -c code/kit/freestanding/stdio.c -o "$stage/stdio.o"
    nm -gP --defined-only "$stage/stdio.o" |
        awk -v prefix="$profile" '$2 == "T" { print $1, prefix "_" $1 }' > "$stage/names"
    objcopy --redefine-syms="$stage/names" "$stage/stdio.o" "$stage/$profile.o"
done
./dimension cc --host "${strict[@]}" -O2 -no-pie -Wl,--gc-sections \
    "$src/compare.c" "$stage"/{guest,baseline}.o -o "$stage/check"
"$stage/check"

./dimension cc --host "${strict[@]}" -Os "$src/report.c" -o "$stage/reference"
"$stage/reference" > "$stage/expected"
app=$stage/report.elf
./dimension cc --make --large --x87-sse2 "${strict[@]}" -Os "$src/report.c" -o "$app"
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the x87/SSE2 console checkout}"
disk=$stage/report.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" "$app" > "$stage/actual"
cat "$stage/expected" "$stage/expected" | cmp - "$stage/actual"
echo 'Two console launches matched Linux, including mixed variadic register and stack arguments.'
