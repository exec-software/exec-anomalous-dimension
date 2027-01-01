#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-zpipe.sh [--link-only]' >&2
    exit 2
fi
: "${NIBZ_ROOT:?set NIBZ_ROOT to the Nibz checkout with engine/thirdparty/zlib}"
: "${ZPIPE_SOURCE:=/usr/share/doc/zlib1g-dev/examples/zpipe.c}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/zpipe guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
# Nibz 88b13703cde0c6ec8789b9a5533dd33d2a2934d0 supplies zlib 1.3.2.
# The public-domain zpipe 1.4 example is distributed with zlib1g-dev.
src=$stage/src
vendor=$NIBZ_ROOT/engine/thirdparty/zlib
mkdir "$src"
units=(adler32 crc32 deflate inffast inflate inftrees trees zutil)
sources=()
for unit in "${units[@]}"; do
    cp -- "$vendor/$unit.c" "$src/"
    sources+=("$src/$unit.c")
done
cp -- "$vendor"/{crc32,deflate,gzguts,inffast,inffixed,inflate,inftrees,trees,zconf,zlib,zutil}.h "$src/"
cp -- "$ZPIPE_SOURCE" "$src/zpipe.c"
(cd "$src" && sha256sum --strict --check --quiet -) < code/tests/zpipe/SHA256SUMS

# zlib's documented smaller hash tables fit the expanded arena. Keep the
# full 32 KiB history window and use identical settings for the Linux oracle.
flags=(-std=c17 -Os -DMAX_MEM_LEVEL=7 -ffunction-sections -fdata-sections -I "$src")
./dimension cc --host "${flags[@]}" "$src/zpipe.c" "${sources[@]}" -o "$stage/host"
objects=()
for unit in "${units[@]}"; do
    ./dimension cc "${flags[@]}" -c "$src/$unit.c" -o "$stage/$unit.o"
    objects+=("$stage/$unit.o")
done
ar rcs "$stage/libz.a" "${objects[@]}"
./dimension cc "${flags[@]}" -c "$src/zpipe.c" -o "$stage/zpipe.o"
app=$stage/zpipe.elf
./dimension vessel-link --expanded --startup --writable-64k --main zpipe --heap-usage --arena-usage \
    "$stage/zpipe.o" "$stage/libz.a" -o "$app"
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
echo 'Unmodified zpipe linked against the eight-object Nibz zlib archive without unresolved imports.'
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the console checkout supporting 64 KiB results}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
fi
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -IB code/tests/zpipe/replay.py "$stage" "$pin" --heap-usage
