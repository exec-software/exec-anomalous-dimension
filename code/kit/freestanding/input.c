/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stddef.h>
#include <stdint.h>

extern int64_t anomalous_vessel_mode(void);

/* The loader sets the INP1 tag and byte count only after copying the
 * snapshot beyond the mailbox in this task's private, non-executable
 * extent. On an older boot the same address is an unmapped guard. */
#ifdef ANOMALOUS_STARTUP
const unsigned char *__dimension_snapshot(size_t *length) {
#else
const unsigned char *anomalous_file_input(size_t *length) {
#endif
    uint64_t count = (uint64_t)anomalous_vessel_mode() - UINT64_C(0x31504e4900000000);
    if (count > 65536)
        return NULL;
    *length = count;
#ifdef ANOMALOUS_CONSOLE_EXPANDED
    return (const unsigned char *)UINT64_C(0x600000102000);
#elif defined(ANOMALOUS_CONSOLE_LARGE)
    return (const unsigned char *)UINT64_C(0x600000010000);
#else
    return (const unsigned char *)UINT64_C(0x600000006000);
#endif
}
