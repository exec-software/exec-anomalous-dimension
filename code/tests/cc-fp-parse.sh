#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-fp-parse.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/number input.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/fp-parse
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
# Bind the parser to the target integer conversions and errno cell,
# then give the guest symbols distinct names for the Linux comparison.
for name in float_parse integer; do
    cpu=()
    if [[ $name == float_parse ]]; then cpu=(--x87-sse2); fi
    ./dimension cc "${cpu[@]}" "${strict[@]}" -ffunction-sections -fdata-sections \
        -c "code/kit/freestanding/$name.c" -o "$stage/$name.o"
done
ld -r "$stage"/{float_parse,integer}.o -o "$stage/parse.o"
nm -gP --defined-only "$stage/parse.o" | awk '$2 == "T" { print $1, "guest_" $1 }' > "$stage/names"
objcopy --redefine-syms="$stage/names" "$stage/parse.o" "$stage/guest.o"
./dimension cc --host "${strict[@]}" -no-pie "$src/compare.c" "$stage/guest.o" -o "$stage/check"
"$stage/check"

./dimension cc --host "${strict[@]}" -c "$src/report.c" -o "$stage/report.o"
./dimension c++ --host "${strict[@]}" "$src/reader.cpp" "$stage/report.o" -o "$stage/reference"
"$stage/reference" > "$stage/expected"
app=$stage/report.elf
if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
    ./dimension c++ --make --libstdc++ --large --x87-sse2 "${strict[@]}" \
        "$src/report.c" "$src/reader.cpp" -o "$stage/gnu.elf"
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ --make --large --x87-sse2 "${strict[@]}" "$src/report.c" "$src/reader.cpp" -o "$app"
if [[ -e $stage/gnu.elf ]]; then cmp "$app" "$stage/gnu.elf"; fi
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the x87/SSE2 console checkout}"
disk=$stage/parse.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" "$app" > "$stage/actual"
cat "$stage/expected" "$stage/expected" | cmp - "$stage/actual"
echo 'Two C and C++ console launches matched Linux on floating-point parsing and range errors.'
