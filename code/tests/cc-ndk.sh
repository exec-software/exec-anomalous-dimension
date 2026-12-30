#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Cross-compile the existing C source. No Android loader or NDK is involved.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
source_root=${NDK_SAMPLE_ROOT:-${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT or NDK_SAMPLE_ROOT}/tools/android-ndk}
revision=f57f75f6791d4720cee2d525d8a2fd286aa40307
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-ndk.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
git -C "$source_root" show "$revision:hello.c" > "$stage/hello.c"
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc --host "${strict[@]}" "$stage/hello.c" -o "$stage/host"
"$stage/host" > "$stage/expected"
printf 'Android on Anomalous\n' | cmp - "$stage/expected"
./dimension cc "${strict[@]}" -c "$stage/hello.c" -o "$stage/hello.o"
./dimension vessel-link --main-void -o "$stage/guest.elf" "$stage/hello.o"
nm -P "$stage/guest.elf" > "$stage/symbols"
for symbol in main write __ny_entry; do grep -Eq "^$symbol T " "$stage/symbols"; done
nm -u "$stage/guest.elf" > "$stage/imports"
[[ ! -s $stage/imports ]]
mv -fT "$stage/guest.elf" build/ndk-hello.elf
mv -fT "$stage/expected" build/ndk-hello.txt
echo 'Linked the unchanged NDK C example as a native Anomalous ELF.'
