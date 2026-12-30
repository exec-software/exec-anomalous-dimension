#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
kit=$PWD/dimension
toolchain=$PWD/code/kit/anomalous.cmake
export NIL_SDK
NIL_SDK=$(realpath -e "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}")
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    ANOMALOUS_ROOT=$(realpath -e "$ANOMALOUS_ROOT")
    export ANOMALOUS_ROOT
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/library search.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"

# Ask CMake for a named library, so it passes -L and -l instead of the
# file path produced for an ordinary target dependency.
cat > CMakeLists.txt <<'CMAKE'
cmake_minimum_required(VERSION 3.22)
project(library_search C)
add_library(answer STATIC answer.c)
set_target_properties(answer PROPERTIES ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/static libs")
add_executable(probe main.c)
add_dependencies(probe answer)
target_link_directories(probe PRIVATE "${CMAKE_BINARY_DIR}/static libs")
target_link_libraries(probe PRIVATE -lanswer)
CMAKE
echo 'int answer(void) { return 42; }' > answer.c
echo 'extern int answer(void); int main(void) { return answer() != 42; }' > main.c
cmake -G Ninja -S . -B project --toolchain "$toolchain"
cmake --build project
main=project/CMakeFiles/probe.dir/main.c.obj
libs="project/static libs"
link=("$kit" vessel-link --main-void)
"${link[@]}" -o direct.elf "$main" "$libs/libanswer.a"
cmp direct.elf project/probe.elf

# A same-named archive in another directory has a different implementation.
# Check directory precedence in both directions and options after the input.
echo 'int answer(void) { return 17; } int alternate(void) { return 1; }' > alternate.c
"$kit" cc -c alternate.c -o alternate.o
ar rcs libanswer.a alternate.o
touch "$libs/libanswer.so" "$libs/libshared.so"
"${link[@]}" -L "$libs" -L. -o selected.elf "$main" -l answer
cmp direct.elf selected.elf
"${link[@]}" -o other.elf -lanswer "$main" -L. "-L$libs"
nm -P other.elf > symbols
grep -q '^alternate T ' symbols

refuse() {
    local reason=$1
    shift
    if LIBRARY_PATH="$PWD" "${link[@]}" -o selected.elf "$main" "$@" > error.log 2>&1; then
        echo "Unexpected link success for $*" >&2
        exit 1
    fi
    grep -Fq -- "$reason" error.log
    cmp direct.elf selected.elf
}
refuse 'cannot find libanswer.a' -lanswer
refuse 'cannot find libc.a' -L. -lc
refuse 'cannot find libshared.a' -L "$libs" -lshared
echo 'GROUP ( libanswer.a )' > libscript.a
refuse 'expected a static archive' -L. -lscript
refuse 'invalid library name' -L. -l../answer
refuse 'invalid library name' -L. -l:libanswer.a
refuse 'missing argument' -L -lanswer
refuse 'missing argument' -l
refuse 'unsupported linker option' -Wl,-rpath,.
echo 'Explicit static library search, directory precedence, missing input and output preservation passed.'
