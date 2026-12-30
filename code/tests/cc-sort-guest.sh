#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/sort guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/rank.elf"
test_app="$stage/sort.elf"
disk="$stage/sort.img"
source=code/examples/rank.c
strict=(-std=c23 -Wall -Wextra -Werror -pedantic-errors)
./dimension cc --host "${strict[@]}" "$source" -o "$stage/host"
./dimension cc --make --large "${strict[@]}" "$source" -o "$app"
./dimension cc --make code/tests/sort.c code/tests/sort.cpp -o "$test_app"
digest() { sha256sum < "$1" | cut -c1-64; }
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(digest "$test_app")" "$test_app" --sha256 "$(digest "$app")" "$app")
unset ANOMALOUS_ROOT NIL_SDK NILCC
printf '80 80 100 55 90 80 43\n' > "$stage/ties"
printf '0\n' > "$stage/none"
printf '4294967295 0 4294967295 22' > "$stage/high"
printf '2\t3\r\n1' > "$stage/missing"
printf '1 %u\n' 1 > "$stage/full"
printf '%u ' {2..1024} >> "$stage/full"
{ cat "$stage/full"; printf '1025'; } > "$stage/many"
printf '2 1 4294967296\n' > "$stage/overflow"
printf '2 1\0 3' > "$stage/nul"
printf 'C and C++ sort and search passed\n' > "$stage/expected"
tasks=("$test_app")
for name in ties none high missing full; do
    "$stage/host" < "$stage/$name" >> "$stage/expected"
    tasks+=(--input "$stage/$name" "$app")
done
printf '1 ranks 1024 of 1024\n' | cmp - <(tail -1 "$stage/expected")
./dimension vessel-launch --sha256 "$pin" "$disk" "${tasks[@]}" > "$stage/out"
cmp "$stage/expected" "$stage/out"
for name in many overflow nul; do
    expected=1
    if [[ $name == many ]]; then expected=2; fi
    code=0
    "$stage/host" < "$stage/$name" > "$stage/expected" || code=$?
    [[ $code == "$expected" && ! -s $stage/expected ]]
    code=0
    ./dimension vessel-launch --sha256 "$pin" "$disk" --input "$stage/$name" "$app" > "$stage/out" || code=$?
    [[ $code == "$expected" && ! -s $stage/out ]]
done
mv -fT "$app" build/rank.elf
echo 'Mixed-language sorting and score lookup matched the host, including ties, capacity and invalid input.'
