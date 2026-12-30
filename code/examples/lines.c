/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 * Number up to fifteen lines from the launch input. Write each line in
 * one console operation, including a newline for an unterminated tail.
 */
#include <stdio.h>

int main(void) {
    char line[481];
    unsigned used = 0, number = 0;
    for (;;) {
        int ch = getchar();
        if (ch == EOF && ferror(stdin))
            return 1;
        // Both output streams share the same fifteen-operation budget.
        if (number == 15 && ch != EOF)
            return 3;
        if (ch != EOF && ch != '\n') {
            if (!ch || used == sizeof line - 1) {
                fputs("Expected text lines of at most 480 bytes.\n", stderr);
                return 2;
            }
            line[used++] = (char)ch;
            continue;
        }
        if (ch == EOF && !used)
            break;
        line[used] = 0;
        if (fprintf(stdout, "%2u  %s\n", ++number, line) < 0)
            return 4;
        used = 0;
    }
    return fflush(stdout) == EOF;
}
