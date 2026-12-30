#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-math.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/math check.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
src=code/tests/math
for profile in cc:math.h c++:cmath; do
    if printf '#include <%s>\n' "${profile#*:}" |
            ./dimension "${profile%:*}" -fsyntax-only - > "$stage/error" 2>&1; then
        echo "Unexpected math support in the default ${profile%:*} profile" >&2
        exit 1
    fi
    grep -q 'Anomalous math requires --x87-sse2' "$stage/error"
done
# Prefix the guest functions and the one errno import to avoid interposing
# on Linux libm. The host reference must call the actual library for each case.
./dimension cc --x87-sse2 "${strict[@]}" -ffunction-sections -fdata-sections \
    -c code/kit/freestanding/math.c -o "$stage/math.o"
objcopy --prefix-symbols=guest_ "$stage/math.o" "$stage/guest.o"
./dimension cc --host "${strict[@]}" -std=c11 -fno-builtin -no-pie \
    "$src/oracle.c" "$stage/guest.o" -lm -o "$stage/oracle"
"$stage/oracle"

./dimension cc --host "${strict[@]}" -std=c11 -fno-builtin -c "$src/classify.c" -o "$stage/host.o"
./dimension c++ --host "${strict[@]}" -std=c++23 -fno-builtin "$src/main.cpp" "$stage/host.o" -lm -o "$stage/ref"
"$stage/ref" > "$stage/expected"
./dimension cc --x87-sse2 "${strict[@]}" -std=c11 -c "$src/classify.c" -o "$stage/c.o"
if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
    ./dimension c++ --make --libstdc++ --large --x87-sse2 "${strict[@]}" -std=c++23 \
        "$src/main.cpp" "$stage/c.o" -o "$stage/gnu.elf"
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
app=$stage/math.elf
./dimension c++ --make --large --x87-sse2 "${strict[@]}" -std=c++23 \
    "$src/main.cpp" "$stage/c.o" -o "$app"
if [[ -e $stage/gnu.elf ]]; then cmp "$stage/gnu.elf" "$app"; fi
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
echo 'C classification and C++ math linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an x87/SSE2 console loader checkout}"
disk=$stage/math.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" "$app" > "$stage/actual"
cat "$stage/expected" "$stage/expected" | cmp - "$stage/actual"
echo 'Scalar math, signed zeros, subnormals, NaNs and domain errors matched on two launches.'
