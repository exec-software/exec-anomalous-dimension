/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Turn a borrowed, fixed-width reading into an owned string. Each
 * iteration releases its storage before the next reading arrives.
 */
#include <anomalous.rite/vessel.h>
#include <stdlib.h>
#include <string.h>

int32_t anomalous_main(void) {
    const char reading[] = {'4', '2'};
    const char suffix[] = " samples received";
    for (unsigned i = 0; i < 320; ++i) {
        char *text = strndup(reading, sizeof reading);
        if (!text)
            return 1;
        char *message = realloc(text, sizeof reading + sizeof suffix);
        if (!message) {
            free(text);
            return 2;
        }
        memcpy(message + sizeof reading, suffix, sizeof suffix);
        int mismatch = strcmp(message, "42 samples received");
        free(message);
        if (mismatch)
            return 3;
    }
    return 0;
}
