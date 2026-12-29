#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a snapshot-enabled checkout}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-streams-guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/lines.elf"
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc --host "${strict[@]}" code/examples/lines.c -o "$stage/host"
./dimension cc "${strict[@]}" -c code/examples/lines.c -o "$stage/lines.o"
./dimension vessel-link --main-void -o "$app" "$stage/lines.o"
disk="$stage/lines.img"
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
printf 'first\n\n\xce\xbb\nlast' > "$stage/normal"
printf '%0480d\n' 7 > "$stage/limit"
printf '%0481d\n' 7 > "$stage/large"
printf 'ok\nzero\0byte\n' > "$stage/zero"
printf '%u\n' {1..15} > "$stage/exact"
printf '%u\n' {1..16} > "$stage/many"
{ cat "$stage/exact"; printf '\0'; } > "$stage/capped"
: > "$stage/empty"
for name in normal limit empty large zero exact many capped; do
    expected=0
    case $name in large|zero) expected=2 ;; many|capped) expected=3 ;; esac
    host=0
    "$stage/host" < "$stage/$name" > "$stage/expected" 2> "$stage/error" || host=$?
    [[ $host == "$expected" ]]
    cat "$stage/error" >> "$stage/expected"
    result=0
    ./dimension vessel-launch --sha256 "$pin" "$disk" --input "$stage/$name" "$app" > "$stage/guest" || result=$?
    [[ $result == "$expected" ]]
    cmp "$stage/expected" "$stage/guest"
done
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" --input "$stage/normal" "$app" "$app" > "$stage/guest"
"$stage/host" < "$stage/normal" | cmp - "$stage/guest"
echo 'Guest lines matched the host for ordinary, empty, absent, malformed and boundary input.'
mv -fT "$app" build/lines.elf
