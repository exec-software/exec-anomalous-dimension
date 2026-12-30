/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>

void __anomalous_assert_fail(const char *location, const char *function, const char *expression) {
    /* A long source path or expression may span multiple console records.
     * Leave space for a whole UTF-8 character before starting the next one. */
    const char *parts[] = {location, function, ": assertion failed: ", expression, "\n"};
    char record[512];
    size_t used = 0;
    for (size_t i = 0; i < sizeof parts / sizeof parts[0]; ++i) {
        for (const char *p = parts[i]; *p; ++p) {
            if (used == sizeof record - 1 ||
                (used > sizeof record - 5 && (*p & 0xc0) != 0x80)) {
                record[used] = 0;
                if (fputs(record, stderr) == EOF)
                    abort();
                used = 0;
            }
            record[used++] = *p;
        }
    }
    record[used] = 0;
    fputs(record, stderr);
    abort();
}
