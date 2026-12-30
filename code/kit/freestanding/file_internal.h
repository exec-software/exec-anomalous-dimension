/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#ifndef ANOMALOUS_FILE_INTERNAL_H
#define ANOMALOUS_FILE_INTERNAL_H
#include <errno.h>
#include <stdio.h>

/* A non-null data pointer denotes a readable snapshot, even at length
 * zero. Only the two console streams have nonzero descriptors. */
struct anomalous_file {
    const unsigned char *data;
    size_t length;
    long position;
    bool eof;
    bool error;
    bool closed;
    unsigned char descriptor;
};

/* The caller must supply a terminator at text[count]. */
int anomalous_console_record(const char *text, size_t count);

static inline int file_error(FILE *stream, int error) {
    stream->error = true;
    errno = error;
    return EOF;
}
#endif
