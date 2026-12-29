#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}"
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/hag words.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
git -C "$HAG_ROOT" archive "$revision" -- legacy/hag/memory/allocator.{c,h} | tar -xf - -C "$stage"
project=code/tests/hag/words
cmake -G Ninja -S "$project" -B "$stage/host" -DHAG_LEGACY="$stage/legacy" -DCMAKE_CXX_STANDARD=23
cmake --build "$stage/host" --parallel 2
host="$stage/host/hag-words"

printf 'Blue blue sky! Green SKY, red\n' > "$stage/normal"
printf '%043d' 1 > "$stage/longest"
printf 'good %044d' 1 > "$stage/overlong"
printf 'w%03d ' {255..0} > "$stage/distinct"
printf 'W255 w123 W123' >> "$stage/distinct"
printf '%s w256' "$(<"$stage/distinct")" > "$stage/excess"
printf 'Ab! %.0s' {1..16384} > "$stage/full"
: > "$stage/empty"
"$host" < "$stage/normal" > "$stage/report"
printf '6 words, 4 distinct\n2  blue\n2  sky\n1  green\n1  red\n' | cmp - "$stage/report"

cmake -G Ninja -S "$project" -B "$stage/target" --toolchain "$PWD/code/kit/anomalous.cmake" \
    -DHAG_LEGACY="$stage/legacy"
cmake --build "$stage/target" --parallel 2
app="$stage/target/hag-words.elf"
disk="$stage/words.img"
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NIL_SDK NILCC

# Fill the arena, then start the same program with fresh state and no input.
tasks=()
for name in normal longest empty full distinct absent normal; do
    if [[ $name == absent ]]; then
        "$host" < /dev/null >> "$stage/expected"
    else
        "$host" < "$stage/$name" >> "$stage/expected"
        tasks+=(--input "$stage/$name")
    fi
    tasks+=("$app")
done
./dimension vessel-launch --sha256 "$pin" "$disk" "${tasks[@]}" > "$stage/actual"
cmp "$stage/expected" "$stage/actual"

# Separate boots preserve both exit codes. Only the diagnostic should appear.
for name in overlong excess; do
    expected=2
    if [[ $name == excess ]]; then expected=3; fi
    code=0
    "$host" < "$stage/$name" > "$stage/out" 2> "$stage/error" || code=$?
    [[ $code == "$expected" && ! -s $stage/out && -s $stage/error ]]
    code=0
    ./dimension vessel-launch --sha256 "$pin" "$disk" --input "$stage/$name" "$app" > "$stage/actual" || code=$?
    [[ $code == "$expected" ]]
    cmp "$stage/error" "$stage/actual"
done
mv -fT "$app" build/hag-words.elf
echo 'HAG word frequencies, fresh state, 64 KiB input and both limit errors matched the hosted build.'
