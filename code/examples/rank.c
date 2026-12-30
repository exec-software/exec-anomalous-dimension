/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Read a query followed by up to 1,024 unsigned decimal scores.
 * Equal scores share the first rank in their group.
 */
#include <ctype.h>
#include <stdckdint.h>
#include <stdio.h>
#include <stdlib.h>

static int descending(const void *left, const void *right) {
    unsigned a = *(const unsigned *)left, b = *(const unsigned *)right;
    return (a < b) - (a > b);
}

// Return 1 for a value, 0 at EOF or -1 for a bad token or read error.
static int read_score(unsigned *out) {
    int ch;
    do {
        ch = getchar();
    } while (isspace(ch));
    if (ch == EOF)
        return ferror(stdin) ? -1 : 0;

    unsigned value = 0;
    do {
        if (!isdigit(ch) || ckd_mul(&value, value, 10u) ||
            ckd_add(&value, value, (unsigned)(ch - '0')))
            return -1;
        ch = getchar();
    } while (ch != EOF && !isspace(ch));
    if (ferror(stdin))
        return -1;
    *out = value;
    return 1;
}

int main(void) {
    static unsigned scores[1024];
    unsigned query, value;
    size_t count = 0;
    if (read_score(&query) != 1)
        return 1;
    int result;
    while ((result = read_score(&value)) > 0) {
        if (count == sizeof scores / sizeof *scores)
            return 2;
        scores[count++] = value;
    }
    if (result < 0)
        return 1;

    qsort(scores, count, sizeof *scores, descending);
    const unsigned *ordered = scores;
    const unsigned *match = bsearch(&query, ordered, count, sizeof *scores, descending);
    if (!match)
        return printf("%u is unranked\n", query) < 0 ? 3 : 0;

    // bsearch can return any match. Walk back over ties.
    while (match != ordered && match[-1] == query)
        --match;
    return printf("%u ranks %zu of %zu\n", query, (size_t)(match - ordered) + 1, count) < 0 ? 3 : 0;
}
