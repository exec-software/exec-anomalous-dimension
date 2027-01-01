/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#ifndef ANOMALOUS_FILE_INTERNAL_H
#define ANOMALOUS_FILE_INTERNAL_H
#include <errno.h>
#include <stdio.h>

#ifdef ANOMALOUS_WRITABLE
enum { temporary_capacity = 65536, output_capacity = ANOMALOUS_WRITABLE == 2 ? 65536 : 4096 };
struct storage {
    unsigned char *bytes;
    size_t length;
    size_t capacity;
};
struct named_output {
    const char *name;
    bool exists;
    struct storage storage;
};
extern struct named_output __dimension_output;
int __dimension_grant(const char *name, const unsigned char *data, size_t size);
int __dimension_writeback(int status);
int __dimension_store(FILE *stream, const void *data, size_t size);
#endif

/* Open files have a non-null data pointer even at length zero.
 * The descriptor field routes stdout and stderr. Other open descriptors
 * are derived from the shared stream slots. */
struct anomalous_file {
    const unsigned char *data;
    size_t length;
    long position;
    bool eof;
    bool error;
    bool closed;
    unsigned char descriptor;
#ifdef ANOMALOUS_WRITABLE
    struct storage *storage;
    bool write_only;
    bool writable;
    bool append;
#endif
};

/* Descriptors beyond stderr share the pool used by fopen and tmpfile. */
FILE *__dimension_file_slot(int descriptor);

/* The caller must supply a terminator at text[count]. */
int anomalous_console_record(const char *text, size_t count);

static inline int file_error(FILE *stream, int error) {
    stream->error = true;
    errno = error;
    return EOF;
}
#endif
