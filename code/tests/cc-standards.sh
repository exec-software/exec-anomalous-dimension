#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Check language features separately from the advertised version macros.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-standards.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/language features.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG

cat > "$stage/readings.c" <<'C'
#include <stddef.h>

unsigned above_limit(const int *samples, size_t n) {
    constexpr int threshold = 21;
    static_assert(threshold > 0);
    unsigned count = 0;
    for (size_t i = 0; i < n; ++i)
        count += samples[i] > threshold;
    return count;
}
C
cat > "$stage/readings.cpp" <<'CPP'
#include <cstddef>
#include <cstdio>

extern "C" unsigned above_limit(const int *, std::size_t);

consteval int from_tenths(int value) { return value / 10; }
constexpr int degrees(int value) {
    if consteval {
        return from_tenths(value);
    } else {
        return value / 10;
    }
}

int main() {
    constexpr int samples[] = {degrees(210), degrees(220), degrees(230), degrees(140), degrees(370)};
    static_assert(samples[0] == 21);
    unsigned count = above_limit(samples, sizeof samples / sizeof *samples);
    if (count != 3 || degrees(static_cast<int>(count * 10)) != 3)
        return 1;
    return std::printf("%u of 5 readings above 21 C\n", count) < 0;
}
CPP

flags=(-Os -Wall -Wextra -Werror -pedantic-errors)
for lang in cc c++; do
    if [[ $lang == cc ]]; then ext=c; std=c23; else ext=cpp; std=c++23; fi
    src=$stage/readings.$ext
    ./dimension "$lang" --host -std="$std" "${flags[@]}" -c "$src" -o "$stage/host-$ext.o"
    ./dimension "$lang" -std="$std" "${flags[@]}" -c "$src" -o "$stage/$ext.o"
    ./dimension "$lang" -std="$std" -dM -E "$src" > "$stage/macros"
    grep -qx '#define __ANOMALOUS__ 1' "$stage/macros"
    grep -qx '#define __STDC_HOSTED__ 0' "$stage/macros"
    grep -qx '#define __x86_64__ 1' "$stage/macros"
    if grep -Eq '^#define (__ANDROID__|__linux__) ' "$stage/macros"; then exit 1; fi
done
./dimension c++ --host "$stage/host-cpp.o" "$stage/host-c.o" -o "$stage/reference"
"$stage/reference" > "$stage/expected"
printf '3 of 5 readings above 21 C\n' | cmp - "$stage/expected"
elf=$stage/readings.elf
./dimension c++ --make --expanded "$stage/cpp.o" "$stage/c.o" -o "$elf"
nm -u "$elf" > "$stage/imports"
test ! -s "$stage/imports"
readelf -Wl "$elf" > "$stage/segments"
if grep -Eq '^[[:space:]]*(DYNAMIC|INTERP) ' "$stage/segments"; then exit 1; fi
echo 'C23 constexpr and C++23 if consteval linked in a freestanding x86-64 program.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
digest=$(sha256sum < "$elf" | cut -c1-64)
pin=$(./dimension vessel-loader -o "$stage/console.img" --sha256 "$digest" "$elf")
unset ANOMALOUS_ROOT NIL_CLANG NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$stage/console.img" "$elf" > "$stage/actual"
cmp "$stage/expected" "$stage/actual"
echo 'The mixed-language guest matched Linux.'
