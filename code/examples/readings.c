/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Parse a mixed-base record without a heap or a host locale.
 */
#include <errno.h>
#include <stdckdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    // Every launch gets a new, zero-initialized error cell.
    if (errno)
        return 1;
    const char *input = "0b101,017,0x1b,-5";
    long total = 0;
    for (;;) {
        char *end;
        errno = 0;
        long value = strtol(input, &end, 0);
        if (end == input || errno || ckd_add(&total, total, value))
            return 2;
        if (!*end)
            break;
        if (*end != ',')
            return 3;
        input = end + 1;
    }
    if (printf("Total = %ld\n", total) < 0)
        return 4;

    // Leave a range error behind. A subsequent task must start clean.
    (void)strtol("9223372036854775808", NULL, 10);
    return errno == ERANGE ? 0 : 5;
}
