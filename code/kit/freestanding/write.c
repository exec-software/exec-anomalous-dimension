/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include "file_internal.h"
#include <string.h>
#include <unistd.h>

FILE *anomalous_standard_output(void) {
    static FILE output;
    output.descriptor = STDOUT_FILENO;
    return &output;
}

FILE *anomalous_standard_error(void) {
    static FILE error;
    error.descriptor = STDERR_FILENO;
    return &error;
}

ssize_t write(int descriptor, const void *buffer, size_t count) {
    char text[512];
    int error = EBADF;
#ifdef ANOMALOUS_WRITABLE
    if (descriptor > STDERR_FILENO) {
        FILE *stream = __dimension_file_slot(descriptor);
        if (!stream || !stream->writable)
            goto failed;
        return __dimension_store(stream, buffer, count);
    }
#endif
    if ((descriptor != STDOUT_FILENO && descriptor != STDERR_FILENO) ||
        (descriptor == STDOUT_FILENO ? stdout : stderr)->closed)
        goto failed;
    if (!count)
        return 0;
#ifdef ANOMALOUS_WRITABLE
    if (descriptor == STDOUT_FILENO && stdout->storage)
        return __dimension_store(stdout, buffer, count);
#endif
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
    return anomalous_console_record(text, count);

failed:
    errno = error;
    return -1;
}

int anomalous_console_record(const char *text, size_t count) {
    if (!count)
        return 0;
    if (count > 511 || !anomalous_rite_valid_text(text, count)) {
        errno = count > 511 ? EMSGSIZE : EILSEQ;
        return EOF;
    }
    int64_t written = anomalous_rite_console_write(text);
    if (written == (int64_t)count)
        return (int)count;
    errno = written == -1 ? EACCES : EIO;
    return EOF;
}
