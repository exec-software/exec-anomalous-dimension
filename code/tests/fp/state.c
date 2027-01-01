/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Keep this translation unit general-register only. The compiler must
 * neither consume the initial state nor clobber our samples across a call.
 */
#include <anomalous.rite/vessel.h>
#include <stdint.h>
#include <string.h>

#ifdef __SSE__
#error "Compile state.c without floating-point code generation"
#endif

extern int calculations(void);
struct image {
    alignas(16) unsigned char bytes[512];
};
static struct image initial, pattern, observed;

static void save(struct image *state) {
    __asm__ volatile("fxsave64 %0" : "=m"(*state) : : "memory");
}

static void restore(const struct image *state) {
    __asm__ volatile("fxrstor64 %0" : : "m"(*state) : "memory");
}

static bool equal(const struct image *left, const struct image *right) {
    /* Ignore reserved bytes, software space and the reported MXCSR mask. */
    const unsigned char *a = left->bytes, *b = right->bytes;
    if (memcmp(a, b, 5) || memcmp(a + 6, b + 6, 22) || memcmp(a + 160, b + 160, 256))
        return false;
    for (int i = 32; i < 160; i += 16)
        if (memcmp(a + i, b + i, 10))
            return false;
    return true;
}

int main(void) {
    save(&initial);
    /* The default control word is 037f and MXCSR is 1f80. */
    pattern.bytes[0] = 0x7f;
    pattern.bytes[1] = 3;
    pattern.bytes[24] = 0x80;
    pattern.bytes[25] = 0x1f;
    if (!equal(&initial, &pattern))
        return 11;
    int status = calculations();
    if (status)
        return status;

    /* Populate eight normal x87 numbers and distinct lanes of all 16
     * XMM registers. Change both rounding controls with exceptions masked. */
    pattern.bytes[1] = 0x0b;
    pattern.bytes[4] = 0xff;
    pattern.bytes[25] = 0x3f;
    for (int i = 32; i < 160; i += 16) {
        pattern.bytes[i] = (unsigned char)i;
        pattern.bytes[i + 7] = 0x80;
        pattern.bytes[i + 8] = 0xff;
        pattern.bytes[i + 9] = 0x3f;
    }
    for (int i = 160; i < 416; ++i)
        pattern.bytes[i] = (unsigned char)(i + 17);
    restore(&pattern);
    for (int i = 0; i < 2; ++i) {
        if (anomalous_rite_console_write("gate\n") != 5)
            return 12;
        save(&observed);
        if (!equal(&pattern, &observed))
            return 13;
    }
    /* Leave dirty state to the terminal gate. The next launch must
     * observe an empty x87 stack and zeroed XMM registers again. */
    return 0;
}
