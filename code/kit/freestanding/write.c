/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <errno.h>
#include <string.h>
#include <unistd.h>

ssize_t write(int descriptor, const void *buffer, size_t count) {
    char text[512];
    int error = EBADF;
    if (descriptor != STDOUT_FILENO)
        goto failed;
    if (!count)
        return 0;
    error = EMSGSIZE;
    if (count >= sizeof text)
        goto failed;
    error = EFAULT;
    if (!buffer)
        goto failed;

    // Validate the exact copy submitted to the text rite. A rejected or
    // partial record must never be retried as a second console operation.
    memcpy(text, buffer, count);
    text[count] = 0;
    error = EILSEQ;
    if (!anomalous_rite_valid_text(text, count))
        goto failed;
    int64_t written = anomalous_rite_console_write(text);
    if (written == (int64_t)count)
        return (ssize_t)count;
    error = written == -1 ? EACCES : EIO;

failed:
    errno = error;
    return -1;
}
