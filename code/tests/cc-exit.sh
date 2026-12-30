#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/exit paths.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" -fsyntax-only code/kit/freestanding/exit.c
./dimension cc "${strict[@]}" -O2 -c code/tests/exit/contexts.c -o "$stage/app.o"

# Call the actual wrapped entry repeatedly in one process. Keep the caller
# in a separate object so GNU ld sees the unresolved reference from Ny.
cat > "$stage/start.S" <<'ASM'
.globl _start
_start:
    mov $11, %ebx
    mov $12, %ebp
    mov $13, %r12d
    mov $14, %r13d
    mov $15, %r14d
    mov $16, %r15d
again:
    call anomalous_main
    mov $1, %edi
    cmp $11, %rbx
    jne done
    cmp $12, %rbp
    jne done
    cmp $13, %r12
    jne done
    cmp $14, %r13
    jne done
    cmp $15, %r14
    jne done
    cmp $16, %r15
    jne done
    mov %eax, %edi
    call check_result
    test %eax, %eax
    jz again
    lea -1(%rax), %edi
done:
    mov $60, %eax
    syscall
.section .note.GNU-stack,"",@progbits
ASM
as --64 --fatal-warnings -o "$stage/start.o" "$stage/start.S"
mkdir "$stage/library"
./code/kit/vessel-library.sh "$stage/library" "$stage/start.o" "$stage/app.o"
ld -static -nostdlib --no-undefined "@$stage/library/heap.ldflags" \
    "$stage/start.o" "$stage/app.o" "$stage/library/libvessel.a" -o "$stage/run"
"$stage/run"
echo 'Repeated exits preserved the full return value, handler state and caller registers.'
