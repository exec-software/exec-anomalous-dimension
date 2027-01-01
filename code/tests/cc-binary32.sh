#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-binary32.sh [--link-only]' >&2
    exit 2
fi
: "${NIL_COMPILER_ROOT:?set NIL_COMPILER_ROOT to a nilcompiler checkout}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/binary32 check.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
# Unmodified NIL compiler reference at c0ad613ec58f245fb6f0c9ba8501db958963803c.
cp -- "$NIL_COMPILER_ROOT/src/binary32.hpp" "$stage/"
(cd "$stage" && sha256sum --check --strict <<'PIN'
b5a0adb3b63144840544b23957aef7958b9aa4f48d857e8d1d7154d9a8fce4c3  binary32.hpp
PIN
)
src=code/tests/binary32
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
c=(-std=c11 "${strict[@]}" -c "$src/casts.c")
cpp=(-std=c++23 "${strict[@]}" -I "$stage" -c "$src/main.cpp")
./dimension cc --host "${c[@]}" -o "$stage/host-c.o"
./dimension c++ --host "${cpp[@]}" -o "$stage/host.o"
./dimension c++ --host "$stage/host.o" "$stage/host-c.o" -o "$stage/reference"
"$stage/reference" > "$stage/expected"
printf '3584 encodings, 100000 doubles, 100000 integers, checksum b91305e2\n' | cmp - "$stage/expected"
# Cross-check the C ABI with a second compiler when available.
if command -v gcc >/dev/null; then
    gcc "${c[@]}" -o "$stage/gcc.o"
    ./dimension c++ --host "$stage/host.o" "$stage/gcc.o" -o "$stage/mixed"
    "$stage/mixed" | cmp - "$stage/expected"
fi
cat "$stage/expected"

app=$stage/binary32.elf
./dimension cc --x87-sse2 "${c[@]}" -o "$stage/casts.o"
./dimension c++ --libstdc++ --x87-sse2 "${cpp[@]}" -o "$stage/main.o"
objdump -d "$stage/casts.o" > "$stage/instructions"
for op in cvtsd2ss cvtss2sd cvtsi2ss; do
    grep -Eq "[[:space:]]${op}q?[[:space:]]" "$stage/instructions" ||
        { echo "Missing scalar conversion $op" >&2; exit 1; }
done
./dimension vessel-link --large --main-void -o "$app" "$stage/main.o" "$stage/casts.o"
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
echo 'The unmodified NIL binary32 reference and scalar C conversions linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an x87/SSE2 console loader checkout}"
disk=$stage/binary32.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" "$app" > "$stage/actual"
cat "$stage/expected" "$stage/expected" | cmp - "$stage/actual"
echo 'Two binary32 launches matched Linux on all conversions.'
