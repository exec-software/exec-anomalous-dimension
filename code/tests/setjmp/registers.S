# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
#
# Exercise the x86-64 System V ABI without depending on the compiler's
# allocation of C variables or on the representation of jmp_buf.
.bss
.balign 8
.Loriginal_sp:
    .quad 0

.text
.globl check_registers
.type check_registers,@function
check_registers:
    push %rbp
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15
    push %rdi
    mov %rsp, .Loriginal_sp(%rip)
    movabs $0x13579bdf2468ace0, %rax
    lea 1(%rax), %rbp
    lea 2(%rax), %rbx
    lea 3(%rax), %r12
    lea 4(%rax), %r13
    lea 5(%rax), %r14
    lea 6(%rax), %r15
.ifdef hosted
    call setjmp
.else
    call __anomalous_setjmp
.endif
    test %eax, %eax
    jne .Lresumed
    mov (%rsp), %rdi
    mov $-123, %esi
    sub $128, %rsp
    .irp reg,ebp,ebx,r12d,r13d,r14d,r15d
        xor %\reg, %\reg
    .endr
    call longjmp
    ud2
.Lresumed:
    cmp $-123, %eax
    jne .Lfailed
    cmp .Loriginal_sp(%rip), %rsp
    jne .Lfailed
    movabs $0x13579bdf2468ace0, %rax
    .irp reg,rbp,rbx,r12,r13,r14,r15
        inc %rax
        cmp %rax, %\reg
        jne .Lfailed
    .endr
    xor %eax, %eax
    jmp .Ldone
.Lfailed:
    mov .Loriginal_sp(%rip), %rsp
    mov $1, %eax
.Ldone:
    pop %rdi
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    pop %rbp
    ret
.size check_registers, . - check_registers
.section .note.GNU-stack,"",@progbits
