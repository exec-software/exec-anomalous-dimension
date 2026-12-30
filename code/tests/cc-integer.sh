#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-integer.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" -ffunction-sections -c code/kit/freestanding/integer.c -o "$stage/integer.o"
nm -u "$stage/integer.o" > "$stage/undefined"
[[ ! -s $stage/undefined ]] || { cat "$stage/undefined" >&2; exit 1; }
objcopy --prefix-symbols=guest_ "$stage/integer.o" "$stage/guest.o"
./dimension cc --host "${strict[@]}" -O2 -no-pie code/tests/integer-reference.c "$stage/guest.o" -o "$stage/check"
"$stage/check"
