# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
#
# Instrument the Ny call only. The binding calls from the page-aligned
# stack top after installing its heap. The data adapter, when present,
# tail-jumps here without changing the incoming stack.
.section .text.dimension_stack,"ax",@progbits
.globl __ny_entry
.type __ny_entry,@function
__ny_entry:
    pushq %rbx
    leaq 16(%rsp), %rdx
    testl $4095, %edx
    jnz .Lfailed

    # Do not touch our saved register or return address. The assembly
    # binding and the application use no red zone.
    cld
    leaq -stack_bytes(%rdx), %rdi
    movl $(stack_bytes - 16), %ecx
    movl $stack_pattern, %eax
    rep stosb
    callq __dimension_measured_entry
    movq %rax, %rbx

    # Scan before any reporting call can disturb the measured interval.
    cld
    leaq (16 - stack_bytes)(%rsp), %rdi
    movl $(stack_bytes - 16), %ecx
    movl $stack_pattern, %eax
    repe scasb
    # SCASB leaves RDI one byte past the first difference, or at RSP
    # with ZF set if the entire interval was untouched.
    movl $16, %eax
    je .Lreport
    leaq 17(%rsp), %rax
    subq %rdi, %rax
.Lreport:
    subq $48, %rsp
    leaq .Lformat(%rip), %rsi
    movq %rsp, %rdi
    movl $(.Lend - .Lformat), %ecx
    rep movsb
    movl $10, %esi
    movl $5, %ecx
.Ldigit:
    xorl %edx, %edx
    divl %esi
    addb $48, %dl
    movb %dl, (.Ldigits - .Lformat - 1)(%rsp,%rcx)
    decl %ecx
    jnz .Ldigit
    movq %rsp, %rdi
    callq anomalous_rite_console_write
    addq $48, %rsp
    cmpq $(.Lend - .Lformat - 1), %rax
    jne .Lfailed
    movq %rbx, %rax
    popq %rbx
    retq
.Lfailed:
    movl $125, %eax
    popq %rbx
    retq
.size __ny_entry, . - __ny_entry
.section .rodata.dimension_stack,"a",@progbits
.Lformat: .ascii "stack write depth >= "
.Ldigits: .asciz "00000 bytes\n"
.Lend:
.section .note.GNU-stack,"",@progbits
