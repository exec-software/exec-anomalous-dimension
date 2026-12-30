# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
#
# The binding has cleared DF and installed the arena. Restore only the
# application's initialized bytes. The mode cell and all BSS precede them.
# The original call's stack and return address remain intact for Ny.
.section .text.dimension_data,"ax",@progbits
.globl __wrap___ny_entry
.type __wrap___ny_entry,@function
__wrap___ny_entry:
    lea __dimension_data_begin(%rip), %rdi
    lea __dimension_data_end(%rip), %rcx
    sub %rdi, %rcx
    lea __dimension_data_image(%rip), %rsi
    rep movsb
    jmp __real___ny_entry
.size __wrap___ny_entry, . - __wrap___ny_entry
.section .note.GNU-stack,"",@progbits
