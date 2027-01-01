#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-deque.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/deque guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/collections/deque.cpp
strict=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors -ffunction-sections -fdata-sections)
for mode in plain checked; do
    target=()
    host=(-fno-exceptions)
    caught=0
    if [[ $mode == checked ]]; then
        target=(--exceptions --x87-sse2)
        host=()
        caught=24
    fi
    env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG \
        ./dimension c++ --host "${strict[@]}" "${host[@]}" "$src" -o "$stage/host"
    "$stage/host" > "$stage/$mode.txt"
    # Sum (index + 1) * value over the retained integers from 257 to 3904.
    printf '24 deque rounds, checksum 261005723184, caught %u\n' "$caught" | cmp - "$stage/$mode.txt"
    ./dimension c++ --libstdc++ "${target[@]}" "${strict[@]}" -MD -MP -MF "$stage/deps" \
        -c "$src" -o "$stage/app.o"
    for header in code/kit/libstdcxx/deque bits/stl_deque.h bits/deque.tcc; do
        grep -Fq "/$header:" "$stage/deps"
    done
    ./dimension vessel-link --expanded --main-void "$stage/app.o" -o "$stage/$mode.elf"
    nm -u "$stage/$mode.elf" > "$stage/imports"
    test ! -s "$stage/imports"
done
echo 'GNU deque linked with and without exceptions. Both Linux checksums matched.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded floating-point console loader checkout}"
for mode in plain checked; do
    app=$stage/$mode.elf
    pin=$(./dimension vessel-loader -o "$stage/$mode.img" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
    env -u ANOMALOUS_ROOT -u NILCC -u NIL_SDK \
        ./dimension vessel-launch --sha256 "$pin" "$stage/$mode.img" "$app" | cmp - "$stage/$mode.txt"
done
echo 'Deque block reuse and checked access matched Linux across both guest profiles.'
