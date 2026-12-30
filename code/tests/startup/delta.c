/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>

/* Count an unmatched tail even when the tolerance covers every byte. */
int delta(FILE *left, FILE *right, unsigned *changed, unsigned *total) {
    const char *text = getenv("TOLERANCE");
    long tolerance = 0;
    if (text) {
        char *end;
        tolerance = strtol(text, &end, 10);
        if (end == text || *end || tolerance < 0 || tolerance > 255)
            return 2;
    }
    for (;;) {
        int a = fgetc(left);
        int b = fgetc(right);
        if (a == EOF && b == EOF)
            break;
        ++*total;
        if (a == EOF || b == EOF || a - b > tolerance || b - a > tolerance)
            ++*changed;
    }
    if (ferror(left) || ferror(right))
        return 2;
    return *changed != 0;
}
