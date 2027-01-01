#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
archive=$sdk/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $archive ]]; then archive=$sdk/libnilruntime_freestanding.a; fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/heap model.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT

# Run the cross-compiled allocator against the actual NIL region and
# lifecycle hooks. Only the Linux exit syscall belongs to the host.
as --64 --fatal-warnings -o "$stage/start.o" <<'ASM'
.globl _start
_start:
    call test_main
    mov %eax, %edi
    mov $60, %eax
    syscall
.section .note.GNU-stack,"",@progbits
ASM
cc=(./dimension cc -std=c23 -Os -ffunction-sections -c)
"${cc[@]}" code/kit/freestanding/string.c -o "$stage/string.o"
for layout in compact large expanded; do
    case $layout in
        compact) bytes=4096 ;;
        large) bytes=16384 ;;
        expanded) bytes=262144 ;;
    esac
    "${cc[@]}" -Wall -Wextra -Werror -pedantic-errors -DHEAP_BYTES="$bytes" \
        code/tests/heap-model.c -o "$stage/model.o"
    "${cc[@]}" "-DANOMALOUS_CONSOLE_${layout^^}=1" -DANOMALOUS_HEAP_USAGE=1 \
        -fdata-sections code/kit/freestanding/alloc.c -o "$stage/alloc.o"
    ld -static -nostdlib --no-undefined --gc-sections --wrap=nyrt_heap_init --wrap=nyrt_context_end \
        "$stage"/{start,model,alloc,string}.o "$archive" -o "$stage/test"
    "$stage/test"
    echo "Checked $layout live and peak bytes after 16,384 operations and eight region resets."
done
