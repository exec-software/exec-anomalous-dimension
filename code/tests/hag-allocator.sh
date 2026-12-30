#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}"
export NIL_SDK
NIL_SDK=$(realpath -e "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}")
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    ANOMALOUS_ROOT=$(realpath -e "$ANOMALOUS_ROOT")
    export ANOMALOUS_ROOT
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/hag allocator.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
git -C "$HAG_ROOT" archive "$revision" -- legacy/hag/memory/allocator.{c,h} | tar -xf - -C "$stage"
project=code/tests/hag/allocator
./dimension cc --host -std=c23 -Wall -Wextra -Werror -I "$stage/legacy" "$project/main.c" \
    "$stage/legacy/hag/memory/allocator.c" -o "$stage/reference"
"$stage/reference" > "$stage/reference.txt"
printf 'HAG allocator completed 320 slab and arena cycles\n' | cmp - "$stage/reference.txt"
cmake -G Ninja -S "$project" -B "$stage/target" --toolchain "$PWD/code/kit/anomalous.cmake" \
    -DHAG_LEGACY="$stage/legacy"
cmake --build "$stage/target" --parallel 2
elf="$stage/target/hag-allocator.elf"
nm -P "$elf" > "$stage/symbols"
for symbol in main __ny_entry hagArenaAlloc hagSlabAlloc malloc free; do
    grep -Eq "^$symbol T " "$stage/symbols"
done
nm -u "$elf" > "$stage/imports"
[[ ! -s $stage/imports ]]
mv -fT "$elf" build/hag-allocator.elf
mv -fT "$stage/reference.txt" build/hag-allocator.txt
echo 'Built the pinned HAG allocator as a C static library and linked the guest probe.'
