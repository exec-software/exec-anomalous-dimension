#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
root=$PWD
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK
archive=$NIL_SDK/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $archive ]]; then archive=$NIL_SDK/libnilruntime_freestanding.a; fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-file.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"
strict=(-c -Wall -Wextra -Werror -pedantic-errors)
"$root/dimension" cc "${strict[@]}" "$root/code/tests/file.c" -o test.o
# The test uses Dimension's own C++ wrappers even with global GNU headers.
env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG "$root/dimension" c++ \
    "${strict[@]}" "$root/code/tests/file.cpp" -o test-cxx.o

cat > start.S <<'ASM'
.globl _start
_start:
    call test_main
    mov %eax, %edi
    mov $60, %eax
    syscall
.section .note.GNU-stack,"",@progbits
ASM
as --64 --fatal-warnings -o start.o start.S
mkdir library
"$root/code/kit/vessel-library.sh" library test.o test-cxx.o
ld -static -nostdlib --no-undefined --section-start=.test_input=0x600000006000 \
    start.o test.o test-cxx.o library/libvessel.a "$archive" -o run
./run
echo 'C and C++ launch streams passed, including empty input, independent cursors and the 64 KiB boundary.'
