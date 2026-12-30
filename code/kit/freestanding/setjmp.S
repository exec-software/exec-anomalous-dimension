# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
#
# Save the caller's post-return stack position. The return slot itself
# can be overwritten by subsequent calls, so copy its contents too.
.section .text.__anomalous_setjmp,"ax",@progbits
.globl __anomalous_setjmp
.type __anomalous_setjmp,@function
__anomalous_setjmp:
    mov %rbx, 0(%rdi)
    mov %rbp, 8(%rdi)
    mov %r12, 16(%rdi)
    mov %r13, 24(%rdi)
    mov %r14, 32(%rdi)
    mov %r15, 40(%rdi)
    lea 8(%rsp), %rax
    mov %rax, 48(%rdi)
    mov (%rsp), %rax
    mov %rax, 56(%rdi)
    xor %eax, %eax
    ret
.size __anomalous_setjmp, . - __anomalous_setjmp

# longjmp(env, 0) makes setjmp return one. All other signed 32-bit
# values return unchanged. Leave the current floating environment alone.
.section .text.longjmp,"ax",@progbits
.globl longjmp
.type longjmp,@function
longjmp:
    mov $1, %eax
    test %esi, %esi
    cmovne %esi, %eax
    mov 0(%rdi), %rbx
    mov 8(%rdi), %rbp
    mov 16(%rdi), %r12
    mov 24(%rdi), %r13
    mov 32(%rdi), %r14
    mov 40(%rdi), %r15
    mov 48(%rdi), %rsp
    jmp *56(%rdi)
.size longjmp, . - longjmp
.section .note.GNU-stack,"",@progbits
