/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/open.h>
#include <stdckdint.h>

extern int64_t anomalous_compare_bytes(const char *left, const char *right, size_t extent);

/* The Ny vessel supplies two borrowed strings. Limit reads to one link
 * message and include its terminator so that a prefix cannot pass. */
int64_t anomalous_vessel_text_equal(const char *left, const char *right) {
    if (!left || !right)
        return 0;
    size_t length = 0;
    while (length < ANOMALOUS_LINK_CAPACITY && left[length])
        ++length;
    size_t extent;
    if (ckd_add(&extent, length, 1) || extent > ANOMALOUS_LINK_CAPACITY)
        return 0;
#ifdef ANOMALOUS_TEST_REUSE
    /* Each snapshot takes at least one 16-byte slot. Even the empty
     * comparison must reuse storage to finish on the single 4 KiB page. */
    for (unsigned i = 0; i < 320; ++i) {
        if (!anomalous_compare_bytes(left, right, extent))
            return 0;
    }
    return 1;
#else
    return anomalous_compare_bytes(left, right, extent);
#endif
}
