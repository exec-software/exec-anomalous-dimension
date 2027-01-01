#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-arena.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/arena pressure.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
./dimension cc -std=c23 -Os -Wall -Wextra -Werror -pedantic-errors \
    -c code/tests/arena.c -o "$stage/test.o"
approvals=()
for layout in compact large expanded; do
    options=()
    if [[ $layout != compact ]]; then options+=("--$layout"); fi
    elf=$stage/$layout.elf
    ./dimension vessel-link "${options[@]}" --main-void "$stage/test.o" -o "$elf"
    approvals+=(--sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
done
echo 'One C object linked against the compact, large and expanded arenas.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
for mode in f p m; do
    printf %s "$mode" > "$stage/$mode"
done
for layout in compact large expanded; do
    case $layout in
        compact) capacity=4096 ;;
        large) capacity=16384 ;;
        expanded) capacity=262144 ;;
    esac
    elf=$stage/$layout.elf
    ./dimension vessel-launch --sha256 "$pin" "$stage/disk.img" \
        --input "$stage/f" "$elf" --input "$stage/p" "$elf" --input "$stage/m" "$elf" > "$stage/actual"
    printf 'f%s\np%s\nm%s\n' "$capacity" "$capacity" "$capacity" | cmp - "$stage/actual"
done
echo 'Nine launches verified slot reuse, alignment padding and moving realloc across live Ny storage.'
