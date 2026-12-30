/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <stdio.h>
#include <string.h>

static char received[512];
static int writes;
static int adjustment;

int64_t anomalous_rite_console_write(const char *text) {
    ++writes;
    size_t size = strlen(text);
    if (size >= sizeof received)
        return -1;
    memcpy(received, text, size + 1);
    return adjustment == -2 ? -1 : (int64_t)size + adjustment;
}

int test_console(void) {
    if (printf("%s", "") || writes || printf("ID %04X", 0x1bu) != 7 ||
            strcmp(received, "ID 001B") || writes != 1)
        return 1;
    if (puts("Ny") != 3 || strcmp(received, "Ny\n") || putchar('a') != 'a' ||
            strcmp(received, "a") || writes != 3)
        return 2;
    if (printf("%s", "\xc3\xa9") != 2 || strcmp(received, "\xc3\xa9") ||
            printf("bad%cend", 0) != EOF || puts("\xc0\x80") != EOF ||
            putchar(0) != EOF || putchar(0xff) != EOF || writes != 4)
        return 3;
    if (printf("%511s", "a") != 511 || received[510] != 'a' || received[511] ||
            printf("%512s", "a") != EOF || puts(received) != EOF || writes != 5)
        return 4;
    for (adjustment = -2; adjustment <= 1; ++adjustment) {
        if (adjustment && (printf("xy") != EOF || puts("xy") != EOF || putchar('z') != EOF))
            return 5;
    }
    return writes != 14 ? 6 : 0;
}
