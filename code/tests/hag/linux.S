# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Linux test entry only. The vessel ELF uses the OS assembly for both calls.
.text
.globl _start
_start:
    call anomalous_main
    mov %eax, %edi
    mov $60, %eax
    syscall
.globl anomalous_rite_console_write
anomalous_rite_console_write:
    push %rdi
    call strlen
    pop %rsi
    mov %rax, %rdx
    mov $1, %edi
    mov $1, %eax
    syscall
    ret
.section .note.GNU-stack,"",@progbits
