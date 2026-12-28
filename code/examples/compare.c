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
    return anomalous_compare_bytes(left, right, extent);
}
