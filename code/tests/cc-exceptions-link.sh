#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
sha256sum --check --strict --quiet code/kit/llvm/SHA256SUMS
mkdir -p build
stage=$(mktemp -d "$PWD/build/C++ unwind.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cat > "$stage/bridge.c" <<'C'
#ifdef __EXCEPTIONS
#error Unexpected exceptions in C
#endif
extern int read_value(void);
int bridge(void) { return read_value() + 1; }
C
cat > "$stage/filter.cpp" <<'CPP'
extern "C" int bridge();
#ifdef __cpp_exceptions
#include <exception>
#include <typeinfo>
#include <new>
struct sample {
    int value;
    sample() : value(37) {}
    ~sample() { value = 0; }
};
sample input;
extern "C" int read_value() { throw input.value; }
int main() {
    try { return bridge(); }
    catch (int n) { return n != 37 || std::uncaught_exceptions(); }
}
#else
extern "C" int read_value() { return -1; }
int main() { return bridge(); }
#endif
CPP
cat > "$stage/CMakeLists.txt" <<'CMAKE'
cmake_minimum_required(VERSION 3.22)
project(filter LANGUAGES C CXX)
add_executable(filter filter.cpp bridge.c)
target_link_options(filter PRIVATE --expanded)
CMAKE

app=$stage/filter.elf
./dimension c++ --make --exceptions --x87-sse2 --expanded "$stage/filter.cpp" "$stage/bridge.c" -o "$app"
cp "$app" "$stage/saved"
if grep -aFq "$PWD/code/kit/" "$app"; then echo 'SDK path embedded in guest' >&2; exit 1; fi
readelf -SW "$app" > "$stage/sections"
if grep -Eq '[.](eh_frame|gcc_except_table)' "$stage/sections"; then exit 1; fi
[[ $(readelf -lW "$app" | grep -c '^  LOAD ') == 2 ]]
nm -u "$app" > "$stage/undefined"
test ! -s "$stage/undefined"
for mode in OFF ON OFF; do
    cmake -S "$stage" -B "$stage/out" -G Ninja --toolchain "$PWD/code/kit/anomalous.cmake" \
        -DANOMALOUS_X87_SSE2=ON -DANOMALOUS_EXCEPTIONS="$mode"
    cmake --build "$stage/out" --parallel 2
    elf=$stage/out/filter.elf
    nm -P "$elf" > "$stage/symbols"
    readelf --debug-dump=frames "$stage/out/CMakeFiles/filter.dir/bridge.c.obj" > "$stage/frames"
    if [[ $mode == ON ]]; then
        grep -q ' FDE ' "$stage/frames"
        grep -q '^__gxx_personality_v0 ' "$stage/symbols"
        grep -q '^__dimension_init_begin ' "$stage/symbols"
        cmp "$app" "$elf"
    else
        if grep -q ' FDE ' "$stage/frames" ||
            grep -Eq '^(__dimension_exceptions|__eh_frame_start|__gxx_personality_v0) ' "$stage/symbols"; then exit 1; fi
        if [[ -f $stage/plain ]]; then cmp "$stage/plain" "$elf"; else cp "$elf" "$stage/plain"; fi
    fi
done
echo 'CMake and Make agree on mixed C/C++ unwind tables and static constructors.'
refuse() {
    local reason=$1
    shift
    if ./dimension vessel-link --main-void -o "$app" "$@" > "$stage/error" 2>&1; then
        echo "unexpected success linking $*" >&2
        exit 1
    fi
    grep -Fq -- "$reason" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/saved" "$app"
}
./dimension c++ --exceptions --x87-sse2 -c "$stage/filter.cpp" -o "$stage/filter.o"
refuse '--exceptions requires' --large "$stage/filter.o"
for marker in '.set __dimension_exceptions,2' '.globl __dimension_exceptions; .set __dimension_exceptions,1'; do
    printf '%s\n.section .note.GNU-stack,"",@progbits\n' "$marker" | as --64 -o "$stage/marker.o"
    refuse 'invalid C++ exceptions object marker' --expanded "$stage/filter.o" "$stage/marker.o"
done
printf '.globl __eh_frame_start\n.set __eh_frame_start,1\n.section .note.GNU-stack,"",@progbits\n' |
    as --64 -o "$stage/boundary.o"
refuse 'reserved unwind boundary' --expanded "$stage/filter.o" "$stage/boundary.o"
echo 'Rejected invalid unwind profiles and reserved boundaries without replacing the executable.'
