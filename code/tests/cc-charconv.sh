#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-charconv.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Wall -Wextra -Werror -pedantic-errors)
for standard in c++17 c++20 c++23 c++26; do
    ./dimension c++ "${strict[@]}" -std="$standard" -fsyntax-only code/tests/charconv.cpp
done
source=code/tests/charconv-reference.cpp
./dimension c++ "${strict[@]}" -std=c++23 -c "$source" -o "$stage/cross.o"
nm -u "$stage/cross.o" > "$stage/undefined"
[[ ! -s $stage/undefined ]] || { cat "$stage/undefined" >&2; exit 1; }
objcopy --prefix-symbols=guest_ "$stage/cross.o" "$stage/guest.o"
./dimension c++ --host "${strict[@]}" -std=c++23 -O2 -no-pie "$source" "$stage/guest.o" -o "$stage/check"
"$stage/check"
