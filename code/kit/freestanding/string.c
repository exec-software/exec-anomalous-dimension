/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 * C ABI for Clang's implicit block operations and NIL's byte/text hooks.
 * The x86-64 vessel has a flat address space and a 64-bit size_t.
 */
#include <stdint.h>
#include <string.h>

extern void *nyrt_mem_copy(void *destination, const void *source, uint64_t count);
extern uint64_t nyrt_str_length(const char *text);
extern int32_t nyrt_str_compare(const char *left, const char *right);

void *memcpy(void *destination, const void *source, size_t count) {
    return nyrt_mem_copy(destination, source, count);
}

void *memmove(void *destination, const void *source, size_t count) {
    unsigned char *out = destination;
    const unsigned char *in = source;
    if ((uintptr_t)out > (uintptr_t)in) {
        while (count) {
            --count;
            out[count] = in[count];
        }
    } else {
        for (size_t index = 0; index < count; ++index)
            out[index] = in[index];
    }
    return destination;
}

void *memset(void *destination, int value, size_t count) {
    unsigned char *out = destination;
    for (size_t index = 0; index < count; ++index)
        out[index] = (unsigned char)value;
    return destination;
}

int memcmp(const void *left, const void *right, size_t count) {
    const unsigned char *a = left;
    const unsigned char *b = right;
    for (size_t index = 0; index < count; ++index) {
        if (a[index] != b[index])
            return (int)a[index] - (int)b[index];
    }
    return 0;
}

size_t strlen(const char *text) {
    return nyrt_str_length(text);
}

int strcmp(const char *left, const char *right) {
    return nyrt_str_compare(left, right);
}
