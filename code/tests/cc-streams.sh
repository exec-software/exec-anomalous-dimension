#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
tests=$(cd "$(dirname "$0")" && pwd -P)
cd "$tests/../.."
root=$PWD
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK
archive=$NIL_SDK/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $archive ]]; then archive=$NIL_SDK/libnilruntime_freestanding.a; fi
mkdir -p build
stage=$(mktemp -d "$root/build/cc-streams.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
export TMPDIR="$stage"
cd "$stage"
strict=(-c -Wall -Wextra -Werror -pedantic-errors)
"$root/dimension" cc "${strict[@]}" "$tests/streams.c" -o test.o
env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG "$root/dimension" c++ \
    "${strict[@]}" "$tests/streams.cpp" -o test-cxx.o

# Pass Linux argc to select a fixture before any use of the standard streams.
cat > start.S <<'ASM'
.globl _start
_start:
    mov (%rsp), %edi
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
./run absent
./run present empty
echo 'C and C++ shared input, separate console streams, errors and closure passed.'
