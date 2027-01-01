#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Compile the pinned, single-threaded LLVM unwinder into the library staging area.
set -euo pipefail
kit=$(cd "$(dirname "$0")" && pwd -P)
driver=$kit/../../dimension
work=$1
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
src=$kit/llvm/libunwind
abi=$kit/llvm/libcxxabi
defs=(-DNDEBUG -D_LIBUNWIND_IS_BAREMETAL -D_LIBUNWIND_IS_NATIVE_ONLY
      -D_LIBUNWIND_HAS_NO_THREADS -D_LIBUNWIND_NO_HEAP -I "$src/include")
opts=(--x87-sse2 -Os -ffunction-sections -fdata-sections -I "$kit/unwind"
      "-ffile-prefix-map=$kit=/dimension/kit")
# The NIL driver handles C and C++. Use Clang's integrated assembler
# directly for LLVM's two preprocessed register-transfer routines.
for unit in UnwindRegistersSave UnwindRegistersRestore; do
    env -u CPATH -u C_INCLUDE_PATH -u CPLUS_INCLUDE_PATH -u CCC_OVERRIDE_OPTIONS \
        "${NIL_CLANG:-clang}" --no-default-config --target=x86_64-unknown-none-elf \
        -x assembler-with-cpp -ffreestanding -nostdlibinc -fno-pic -Wa,--noexecstack \
        "${defs[@]}" -c "$src/src/$unit.S" -o "$work/$unit.o"
done
"$driver" c++ --rtti --unwind-tables "${opts[@]}" "${defs[@]}" \
    -c "$src/src/libunwind.cpp" -o "$work/libunwind.o"
"$driver" cc --unwind-tables "${opts[@]}" "${defs[@]}" \
    -c "$src/src/UnwindLevel1.c" -o "$work/UnwindLevel1.o"
for source in "$abi"/src/{cxa_exception,cxa_exception_storage,cxa_personality,stdlib_exception}.cpp \
              "$kit"/freestanding/{exceptions,stdexcept}.cpp; do
    name=${source##*/}
    "$driver" c++ --exceptions "${opts[@]}" -DNDEBUG -D_LIBCXXABI_HAS_NO_THREADS \
        -I "$src/include" -I "$abi/include" -I "$abi/src" -c "$source" -o "$work/${name%.cpp}.o"
done
