#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-rtti.sh [--link-only]' >&2
    exit 2
fi
sha256sum --strict --check code/kit/llvm/SHA256SUMS
mkdir -p build
stage=$(mktemp -d "$PWD/build/C++ type info.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/rtti
strict=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors)

# Use the actual exception types on Linux. The freestanding program runs
# the same two bad operations, with task failure in place of unwinding.
./dimension c++ --host "${strict[@]}" "$src/main.cpp" "$src/library.cpp" -o "$stage/clang"
printf c > "$stage/cast"
printf t > "$stage/typeid"
: > "$stage/normal"
reference() {
    local mode status
    for mode in normal cast typeid; do
        status=0
        "$stage/$1" < "$stage/$mode" > "$stage/$1-$mode" || status=$?
        if [[ $mode == normal ]]; then
            [[ $status == 0 ]]
        else
            [[ $status == 70 ]]
            printf 'C++ bad_%s' "$mode" | cmp - "$stage/$1-$mode"
        fi
    done
}
reference clang
cat "$stage/clang-normal"
if command -v g++ >/dev/null; then
    g++ "${strict[@]}" "$src/main.cpp" "$src/library.cpp" -o "$stage/gcc"
    reference gcc
    for mode in normal cast typeid; do cmp "$stage/clang-$mode" "$stage/gcc-$mode"; done
fi

if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
    for unit in main library; do
        ./dimension c++ --libstdc++ --rtti "${strict[@]}" -c "$src/$unit.cpp" -o "$stage/gnu-$unit.o"
    done
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
for unit in main library; do
    ./dimension c++ --rtti "${strict[@]}" -c "$src/$unit.cpp" -o "$stage/$unit.o"
    if [[ -f $stage/gnu-$unit.o ]]; then cmp "$stage/gnu-$unit.o" "$stage/$unit.o"; fi
done
nm -u "$stage/main.o" > "$stage/imports"
for symbol in __dynamic_cast __cxa_bad_cast __cxa_bad_typeid; do
    grep -q " U $symbol$" "$stage/imports"
done
# The unused archive member has an ordinary vtable with no descriptor.
# It must not affect a link until the application actually selects it.
./dimension c++ "${strict[@]}" -c - -o "$stage/plain.o" <<'CPP'
struct plain { virtual int read() const; };
int plain::read() const { return 1; }
CPP
ar rcs "$stage/libtypes.a" "$stage/library.o" "$stage/plain.o"
app=$stage/types.elf
link=(./dimension vessel-link --expanded --main-void -o "$app" "$stage/main.o" "$stage/libtypes.a")
"${link[@]}"
if grep -aFq "$PWD/code/kit/llvm" "$app"; then echo 'SDK path embedded in guest' >&2; exit 1; fi
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
cp "$app" "$stage/saved"
refuse() {
    if "${link[@]}" "$1" > "$stage/error" 2>&1; then echo "Unexpected link of $1" >&2; exit 1; fi
    grep -Fq -- "$2" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/saved" "$app"
}
refuse "$stage/plain.o" 'compile every polymorphic C++ class with --rtti'
# Both symbols can exist even though the chosen COMDAT table has a null
# RTTI slot. A symbol-name check would accept this pair.
cat > "$stage/shared.hpp" <<'CPP'
struct shared_type { virtual int read() const { return 1; } };
CPP
./dimension c++ "${strict[@]}" -include "$stage/shared.hpp" -c - -o "$stage/unmarked.o" <<'CPP'
shared_type *allocate() { static shared_type value; return &value; }
CPP
./dimension c++ --rtti "${strict[@]}" -include "$stage/shared.hpp" -c - -o "$stage/descriptor.o" <<'CPP'
#include <typeinfo>
const std::type_info &descriptor() { return typeid(shared_type); }
CPP
ld -r "$stage/unmarked.o" "$stage/descriptor.o" -o "$stage/combined.o"
nm "$stage/combined.o" > "$stage/names"
grep -q ' _ZTI11shared_type$' "$stage/names"
grep -q ' _ZTV11shared_type$' "$stage/names"
refuse "$stage/combined.o" 'compile every polymorphic C++ class with --rtti'
for marker in '.set __dimension_rtti,2' '.globl __dimension_rtti; .set __dimension_rtti,1'; do
    printf '%s\n.section .note.GNU-stack,"",@progbits\n' "$marker" | as --64 -o "$stage/marker.o"
    refuse "$stage/marker.o" 'invalid C++ RTTI object marker'
done
echo 'C++ archive selection, host import checks and RTTI link refusals passed.'

# C remains unchanged. Only the C++ object should acquire the RTTI import.
cat > "$stage/value.c" <<'C'
#ifdef __GXX_RTTI
#error Unexpected C++ type information in C
#endif
int value(void) { return 'i'; }
C
cat > "$stage/probe.cpp" <<'CPP'
extern "C" int value();
#ifdef __cpp_rtti
#include <typeinfo>
int main() { return value() != typeid(int).name()[0]; }
#else
#include <exception>
int main() {
    std::exception error;
    return !error.what()[0] || value() != 'i';
}
#endif
CPP
if ./dimension cc --rtti -fsyntax-only "$stage/value.c" > "$stage/error" 2>&1; then exit 1; fi
grep -q -- '--rtti requires freestanding C++' "$stage/error"
if ./dimension c++ -fsyntax-only "$src/main.cpp" > "$stage/error" 2>&1; then exit 1; fi
grep -q 'Enable RTTI for both translation units' "$stage/error"

./dimension c++ --make --expanded --rtti "$stage/probe.cpp" "$stage/value.c" -o "$stage/make.elf"
cat > "$stage/CMakeLists.txt" <<'CMAKE'
cmake_minimum_required(VERSION 3.22)
project(types LANGUAGES C CXX)
add_executable(probe probe.cpp value.c)
target_link_options(probe PRIVATE --expanded)
CMAKE
for mode in OFF ON OFF; do
    cmake -S "$stage" -B "$stage/out" -G Ninja --toolchain "$PWD/code/kit/anomalous.cmake" \
        -DANOMALOUS_RTTI="$mode"
    cmake --build "$stage/out" --parallel 2
    elf=$stage/out/probe.elf
    nm "$elf" > "$stage/names"
    if [[ $mode == ON ]]; then
        grep -q ' _ZTIi$' "$stage/names"
        cmp "$stage/make.elf" "$elf"
    else
        if grep -q ' _ZTIi$' "$stage/names"; then exit 1; fi
        if [[ -f $stage/baseline ]]; then cmp "$stage/baseline" "$elf"; else cp "$elf" "$stage/baseline"; fi
    fi
done
echo 'Make and CMake agreed on C++ RTTI. Switching it off restored the original mixed-language ELF.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
disk=$stage/types.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
status=0
./dimension vessel-launch --transcript "$stage/log" --sha256 "$pin" "$disk" \
    "$app" --input "$stage/cast" "$app" "$app" --input "$stage/typeid" "$app" "$app" \
    > "$stage/actual" || status=$?
[[ $status == 70 ]]
cat "$stage"/clang-{normal,cast,normal,typeid,normal} | cmp - "$stage/actual"
python3 -B - "$stage/log" <<'PY'
import json
import sys

with open(sys.argv[1]) as stream:
    codes = [row["code"] for row in map(json.loads, stream)
             if row["event"] == "kernel.console_vessel.exited"]
if codes != [0, 70, 0, 70, 0]:
    raise SystemExit(f"Unexpected RTTI statuses {codes}")
PY
echo 'Five launches verified casts, type identities and a fresh run after each failing operation.'
