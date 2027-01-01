#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-fp-link.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/FP links.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cat > "$stage/value.c" <<'C'
#ifdef __ANOMALOUS_X87_SSE2__
static volatile long double initial = 1.25L;
int value(void) { return initial * 2 == 2.5L; }
#else
int value(void) { return 1; }
#endif
C
cat > "$stage/main.cpp" <<'CPP'
#include <array>
#include <atomic>
#include <limits>
#include <memory>
#include <string>
#ifdef __ANOMALOUS_X87_SSE2__
static_assert(std::numeric_limits<long double>::digits == 64);
static_assert(std::array<double, 2>{1.5, 2.5}[1] == 2.5);
#endif
extern "C" int value(void);
int main() { return *std::make_unique<int>(value()) != 1; }
CPP
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc --make --x87-sse2 "${strict[@]}" -g -c "$stage/value.c" -o "$stage/value.o"
ar rcs "$stage/value.a" "$stage/value.o"
./dimension c++ --libstdc++ "${strict[@]}" -c "$stage/main.cpp" -o "$stage/main.o"
printf 'int main(void) { return 0; }\n' | ./dimension cc -c - -o "$stage/plain.o"
app=$stage/test.elf
link=(./dimension vessel-link --main-void -o "$app")
check() {
    nm -P "$1" > "$stage/symbols"
    grep -Eq "^anomalous_ny_vessel_$2 A $3( |$)" "$stage/symbols"
    count=$(grep -Ec '^__dimension_x87_sse2 a 1( |$)' "$stage/symbols" || true)
    [[ $count == "$4" ]]
}
# Both entry objects are general-register builds. Only a selected
# archive member can change the CPU requirements of either executable.
layouts=(large)
if [[ -n ${ANOMALOUS_ROOT:-} || -d .execute/toolchain/ny-vessel-12a7ab6 ||
      -d .execute/toolchain/ny-vessel-f8aad67 ]]; then
    layouts+=(expanded)
fi
for layout in "${layouts[@]}"; do
    "${link[@]}" "--$layout" "$stage/plain.o" "$stage/value.a"
    check "$app" "$layout" 1 0
    "${link[@]}" "--$layout" "$stage/main.o" "$stage/value.a"
    check "$app" "$layout" 2 1
    check "$app.debug" "$layout" 2 1
    objcopy --remove-section='.debug_*' "$app.debug" "$stage/saved"
    cmp "$stage/saved" "$app"
done
cp "$app.debug" "$stage/saved.debug"
refuse() {
    local reason=$1
    shift
    if "${link[@]}" "$@" > "$stage/error" 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
    grep -Fq -- "$reason" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/saved" "$app"
    cmp "$stage/saved.debug" "$app.debug"
}
refuse '--x87-sse2 requires --large or --expanded' "$stage/main.o" "$stage/value.a"
for definition in '.set __dimension_x87_sse2,2' '.globl __dimension_x87_sse2; .set __dimension_x87_sse2,1'; do
    printf '%s\n.section .note.GNU-stack,"",@progbits\n' "$definition" | as --64 -o "$stage/bad.o"
    refuse 'invalid x87/SSE2 object marker' --large "$stage/plain.o" "$stage/bad.o"
done
printf '.globl anomalous_ny_vessel_large\n.set anomalous_ny_vessel_large,2\n.section .note.GNU-stack,"",@progbits\n' |
    as --64 -o "$stage/bad.o"
refuse 'reserved layout marker' --large "$stage/plain.o" "$stage/bad.o"
echo 'Archive selection, debug companions and rejection of invalid CPU markers passed.'

# Reconfigure a single build tree. The switch must reach both compilers
# and switching back must reproduce the original general-register ELF.
cat > "$stage/CMakeLists.txt" <<'CMAKE'
cmake_minimum_required(VERSION 3.22)
project(fp LANGUAGES C CXX)
add_library(sample STATIC value.c)
add_executable(example main.cpp)
target_link_libraries(example PRIVATE sample)
target_link_options(example PRIVATE --large)
CMAKE
for mode in OFF ON OFF; do
    cmake -S "$stage" -B "$stage/out" -G Ninja --toolchain "$PWD/code/kit/anomalous.cmake" \
        -DANOMALOUS_GNU_HEADERS=ON -DANOMALOUS_X87_SSE2="$mode"
    cmake --build "$stage/out" --parallel 2
    example=$stage/out/example.elf
    if [[ $mode == ON ]]; then
        check "$example" large 2 2
    else
        check "$example" large 1 0
        if [[ -f $stage/baseline ]]; then cmp "$stage/baseline" "$example"; else cp "$example" "$stage/baseline"; fi
    fi
done
echo 'CMake switched both GNU C++ and C objects to x87/SSE2 and restored the original ELF.'
