/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <ctype.h>
#include <limits.h>
#include <stdio.h>

static_assert(UCHAR_MAX == 255 && EOF == -1);

int test_ctype(void) {
    // Check the entire stream domain, including all bytes above ASCII.
    for (int c = EOF; c <= UCHAR_MAX; ++c) {
        bool lower = c >= 'a' && c <= 'z';
        bool upper = c >= 'A' && c <= 'Z';
        bool digit = c >= '0' && c <= '9';
        bool hex = digit || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
        bool blank = c == ' ' || c == '\t';
        bool space = blank || c == '\n' || c == '\r' || c == '\v' || c == '\f';
        bool punct = (c >= '!' && c <= '/') || (c >= ':' && c <= '@') ||
                     (c >= '[' && c <= '`') || (c >= '{' && c <= '~');
        if (!!isalpha(c) != (lower || upper) || !!islower(c) != lower || !!isupper(c) != upper)
            return 1;
        if (!!isalnum(c) != (lower || upper || digit) || !!isdigit(c) != digit || !!isxdigit(c) != hex)
            return 2;
        if (!!isblank(c) != blank || !!isspace(c) != space ||
            !!iscntrl(c) != ((c >= 0 && c < 32) || c == 127))
            return 3;
        if (!!isgraph(c) != (c > 32 && c < 127) || !!isprint(c) != (c >= 32 && c < 127) ||
            !!ispunct(c) != punct)
            return 4;
        if (tolower(c) != (upper ? c - 'A' + 'a' : c) || toupper(c) != (lower ? c - 'a' + 'A' : c))
            return 5;
    }
    return 0;
}
