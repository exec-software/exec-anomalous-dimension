/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>

int main(int argc, char **argv) {
    if (argc != 1 || !argv || !argv[0] || argv[1])
        return 1;

    /* Fourteen ordered records, including UTF-8 and JSON metacharacters. */
    for (int i = 0; i < 14; ++i) {
        if (printf("%02d\t\"\\\xce\xbb\n", i) != 8)
            return 2;
    }
    if (printf("%0510d\n", 7) != 511)
        return 3;

    /* Both links share the same object. Only "overflow" asks for write 16. */
    if (argv[0][0] == 'o') {
        putchar('!');
        return 4;
    }
    return -37;
}
