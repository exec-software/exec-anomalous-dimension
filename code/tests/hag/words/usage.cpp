// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Test wrapper only. The application and HAG allocator stay unchanged.
#include <hag/memory/allocator.h>
#include <cstdio>
#include <stdlib.h>

#if !defined(__ANOMALOUS__) || !defined(__x86_64__)
#error "Stack observations require the Anomalous x86-64 console"
#endif

extern int hag_words_app();
extern "C" uint64_t nyrt_heap_used(void);
extern "C" void mark_stack(unsigned pattern);
extern "C" unsigned stack_written(unsigned pattern);

static size_t occupied;

extern "C" void observe_destroy(HagArenaAllocator *arena) {
    occupied = hagArenaGetOffset(arena);
    hagArenaDestroy(arena);
}

// Require the large layout at link time. The stack is one page, but the
// input mapping moves it. Both leaves operate below their return address
// with no stack frame and the Anomalous toolchain disables the red zone.
asm(R"(
    .pushsection .rodata.hag_layout,"a",@progbits
    .quad anomalous_ny_vessel_large
    .popsection
    .pushsection .text.hag_probe,"ax",@progbits
    .globl mark_stack
mark_stack:
    movl %edi, %eax
    movq %rsp, %rdi
    andq $-4096, %rdi
    movq %rsp, %rcx
    subq %rdi, %rcx
    cld
    rep stosb
    ret
    .globl stack_written
stack_written:
    movl %edi, %eax
    movq %rsp, %rdi
    andq $-4096, %rdi
    movq %rsp, %rcx
    subq %rdi, %rcx
    jz 1f
    cld
    repe scasb
    je 1f
    leaq -1(%rdi), %rax
    andl $4095, %eax
    negl %eax
    addl $4096, %eax
    ret
1:  xorl %eax, %eax
    ret
    .popsection
)");

int main() {
    if (nyrt_heap_used() != 0)
        return 90;
    mark_stack(STACK_PATTERN);
    const int status = hag_words_app();
    const unsigned depth = stack_written(STACK_PATTERN);
    const auto reserved = nyrt_heap_used();

    // After destroy, the full arena should be reusable, down to the last slot.
    void *all = malloc(16384);
    const auto capacity = nyrt_heap_used();
    if (!all || malloc(1) || capacity != 16384)
        return 91;
    free(all);
    if (std::printf("HAG usage %u %u %u %u\n", unsigned(occupied), unsigned(reserved),
                    depth, unsigned(capacity)) < 0)
        return 92;
    return status;
}
