#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-sort.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" -ffunction-sections -c code/kit/freestanding/sort.c -o "$stage/sort.o"
nm -u "$stage/sort.o" > "$stage/undefined"
[[ ! -s $stage/undefined ]] || { cat "$stage/undefined" >&2; exit 1; }
objcopy --prefix-symbols=guest_ "$stage/sort.o" "$stage/guest.o"
./dimension cc --host "${strict[@]}" -O2 -no-pie code/tests/sort-reference.c "$stage/guest.o" -o "$stage/check"
"$stage/check"

# Exercise the C17 ABI, C23 macro, C++23 function and C++26 overloads. Keep the guest
# functions separate from libc, including when running the test on Linux.
for std in c17 c23; do
    cxx=c++23
    if [[ $std == c23 ]]; then cxx=c++26; fi
    ./dimension c++ "${strict[@]}" -std="$cxx" -c code/tests/sort.cpp -o "$stage/cxx.o"
    ./dimension cc "${strict[@]}" -std="$std" -c code/tests/sort.c -o "$stage/$std.o"
    ld -r "$stage/$std.o" "$stage/cxx.o" "$stage/sort.o" -o "$stage/app.o"
    objcopy --redefine-sym _Z4mainv=main --redefine-sym qsort=guest_qsort --redefine-sym bsearch=guest_bsearch "$stage/app.o"
    ./dimension cc --host -no-pie "$stage/app.o" -o "$stage/run"
    "$stage/run"
done
