#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the snapshot-enabled checkout}"
export ANOMALOUS_ROOT NIL_SDK
ANOMALOUS_ROOT=$(realpath -e "$ANOMALOUS_ROOT")
NIL_SDK=$(realpath -e "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}")
stage=$(mktemp -d "$PWD/build/cmake guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
# Clang gives ordinary freestanding C++ main C++ linkage. Exercise the
# second signature and check the writable name and argv terminator.
cat > "$stage/arguments.cpp" <<'CPP'
#include <cstdio>
#include <cstring>
int main(int argc, char **argv) {
    if (argc != 1 || !argv || !argv[0] || argv[1] || std::strcmp(argv[0], "hello"))
        return 1;
    argv[0][0] = 'H';
    return std::puts(argv[0]) < 0 ? 2 : 0;
}
CPP
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ -c "$stage/arguments.cpp" -o "$stage/arguments.o"
./dimension vessel-link --main hello -o "$stage/arguments.elf" "$stage/arguments.o"
cp "$stage/arguments.elf" "$stage/original.elf"
if ./dimension vessel-link --main-void -o "$stage/arguments.elf" "$stage/arguments.o" > "$stage/error" 2>&1; then
    echo 'Mismatched C++ main was accepted.' >&2
    exit 1
fi
cmp "$stage/original.elf" "$stage/arguments.elf"
printf '%0130d\tsecond\r\nthird\nlast' 7 > "$stage/words"
: > "$stage/empty"
read -r lines words bytes < <(wc -lwc < "$stage/words")
printf '%s lines, %s words, %s bytes\n' "$lines" "$words" "$bytes" > "$stage/expected"
cat build/ndk-hello.txt >> "$stage/expected"
printf 'Hello\n0 lines, 0 words, 0 bytes\n' >> "$stage/expected"
programs=(build/count.elf build/ndk-hello.elf "$stage/arguments.elf")
selections=(--input "$stage/words" build/count.elf build/ndk-hello.elf "$stage/arguments.elf"
            --input "$stage/empty" build/count.elf)
if [[ -n ${HAG_ROOT:-} ]]; then
    ./code/tests/hag-allocator.sh
    # The direct and CMake links must agree on the entire HAG Info file,
    # including the symbol table covered by the OS approval.
    ./code/tests/hag-snapshot.sh
    git -C "$HAG_ROOT" archive 93c464c6c6256b142bb0cef3bae3f3eb03b63326 -- \
        legacy/tools/hag-info/main.c legacy/hag/{api/api.h,utils/platform.h} | tar -xf - -C "$stage"
    cmake -G Ninja -S code/tests/hag/info -B "$stage/info" --toolchain "$PWD/code/kit/anomalous.cmake" \
        -DHAG_LEGACY="$stage/legacy"
    cmake --build "$stage/info" --parallel 2
    cmp build/hag-snapshot.elf "$stage/info/hag-snapshot.elf"
    programs+=("$stage/info/hag-snapshot.elf" build/hag-allocator.elf)
    selections+=(--input build/hag-snapshot.bin "$stage/info/hag-snapshot.elf")
    cat build/hag-snapshot.txt >> "$stage/expected"
    selections+=(build/hag-allocator.elf)
    cat build/hag-allocator.txt >> "$stage/expected"
fi
approvals=()
for elf in "${programs[@]}"; do
    approvals+=(--sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
done
disk="$stage/test.img"
pin=$(./dimension vessel-loader -o "$disk" "${approvals[@]}")
unset NIL_SDK NILCC ANOMALOUS_ROOT
./dimension vessel-launch --sha256 "$pin" "$disk" "${selections[@]}" > "$stage/guest"
cmp "$stage/expected" "$stage/guest"
cat "$stage/guest"
