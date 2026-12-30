#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Build the original HAG utility from a pinned checkout without running
# its build scripts or touching the host's graphics devices.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
root=$PWD
kit=$root/dimension
files=$root/code/tests/hag
export NIL_SDK
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
host=$(cd "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the OS checkout}" && pwd -P)
hag=$(cd "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}" && pwd -P)
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
mkdir -p build
stage=$(mktemp -d "$root/build/hag.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
git -C "$hag" archive "$revision" -- legacy/tools/hag-info/main.c \
    legacy/hag/{api/api.h,utils/platform.h} | tar -xf - -C "$stage"
echo "Compiling HAG Info from exec-hag $revision"
cd "$stage"
source=legacy/tools/hag-info/main.c
strict=(-std=c23 -Wall -Wextra -Werror -I legacy)
"$kit" cc "${strict[@]}" -c "$source" -o hag.o
"$kit" cc "${strict[@]}" -c "$files/platform.c" -o platform.o
ANOMALOUS_ROOT="$host" "$kit" vessel-link --main hag-info -o hag-info.elf hag.o platform.o
nm -u hag-info.elf > imports
[[ ! -s imports ]]
nm -P hag-info.elf > symbols
for symbol in main anomalous_main __ny_entry hagPlatformEnumerateDrmDevices printf anomalous_rite_console_write; do
    grep -Eq "^$symbol T " symbols
done

# Reuse the two target objects in an executable with a Linux write adapter.
# Compare against the same source and platform policy with hosted libc.
"$kit" cc --host "${strict[@]}" "$source" "$files/platform.c" -o reference
./reference > expected.txt
"$kit" cc -c '-DANOMALOUS_PROGRAM_NAME="hag-info"' "$root/code/kit/main.c" -o main.o
as --64 --fatal-warnings -o linux.o "$files/linux.S"
archive=$NIL_SDK/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $archive ]]; then archive=$NIL_SDK/libnilruntime_freestanding.a; fi
mkdir library
"$root/code/kit/vessel-library.sh" library linux.o main.o hag.o platform.o
ld -static -nostdlib --no-undefined @library/heap.ldflags linux.o main.o hag.o platform.o \
    library/libvessel.a "$archive" -o check
./check > hag-info.txt
cmp expected.txt hag-info.txt
[[ $(wc -c < hag-info.txt) == 172 ]]
grep -Fxq 'No DRM render nodes found.' hag-info.txt
cat hag-info.txt
mv -fT hag-info.elf "$root/build/hag-info.elf"
mv -fT hag-info.txt "$root/build/hag-info.txt"
echo 'Linked build/hag-info.elf. All 172 output bytes matched the hosted reference.'
