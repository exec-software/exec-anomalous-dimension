/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <stdckdint.h>
#include <stdio.h>
#include <string.h>

extern const unsigned char *anomalous_file_input(size_t *length);

struct anomalous_file {
    const unsigned char *data;
    size_t length;
    long position;
    bool eof;
    bool error;
};

static FILE streams[FOPEN_MAX];

FILE *fopen(const char *name, const char *mode) {
    int error = EINVAL;
    if (!name || !mode)
        goto failed;
    if (*mode == 'w' || *mode == 'a') {
        error = EROFS;
        goto failed;
    }
    if (*mode++ != 'r')
        goto failed;
    if (*mode == 'b')
        ++mode;
    if (*mode) {
        if (*mode == '+')
            error = EROFS;
        goto failed;
    }

    error = ENOENT;
    if (strcmp(name, "input"))
        goto failed;
    size_t length;
    const unsigned char *data = anomalous_file_input(&length);
    if (!data)
        goto failed;
    for (FILE *stream = streams; stream != streams + FOPEN_MAX; ++stream) {
        if (!stream->data) {
            *stream = (FILE){.data = data, .length = length};
            return stream;
        }
    }
    error = EMFILE;
failed:
    errno = error;
    return NULL;
}

int fclose(FILE *stream) {
    if (!stream || !stream->data) {
        errno = EBADF;
        return EOF;
    }
    stream->data = NULL;
    return 0;
}

int fgetc(FILE *stream) {
    if ((size_t)stream->position >= stream->length) {
        stream->eof = true;
        return EOF;
    }
    return stream->data[stream->position++];
}

int getc(FILE *stream) {
    return fgetc(stream);
}

size_t fread(void *out, size_t size, size_t count, FILE *stream) {
    if (!size || !count)
        return 0;
    size_t bytes;
    if (ckd_mul(&bytes, size, count)) {
        errno = EOVERFLOW;
        stream->error = true;
        return 0;
    }
    size_t start = (size_t)stream->position;
    size_t left = start < stream->length ? stream->length - start : 0;
    if (bytes > left) {
        stream->eof = true;
        bytes = left;
    }
    if (bytes)
        memcpy(out, stream->data + start, bytes);
    stream->position += (long)bytes;
    return bytes / size;
}

char *fgets(char *out, int size, FILE *stream) {
    if (size <= 0) {
        errno = EINVAL;
        stream->error = true;
        return NULL;
    }
    int used = 0;
    while (used < size - 1) {
        int value = fgetc(stream);
        if (value == EOF) {
            if (!used)
                return NULL;
            break;
        }
        out[used++] = (char)value;
        if (value == '\n')
            break;
    }
    out[used] = 0;
    return out;
}

int fseek(FILE *stream, long offset, int origin) {
    long base, position;
    switch (origin) {
        case SEEK_SET: base = 0; break;
        case SEEK_CUR: base = stream->position; break;
        case SEEK_END: base = (long)stream->length; break;
        default: errno = EINVAL; return -1;
    }
    if (ckd_add(&position, base, offset)) {
        errno = EOVERFLOW;
        return -1;
    }
    if (position < 0) {
        errno = EINVAL;
        return -1;
    }
    stream->position = position;
    stream->eof = false;
    return 0;
}

long ftell(FILE *stream) {
    return stream->position;
}

void rewind(FILE *stream) {
    stream->position = 0;
    clearerr(stream);
}

int feof(FILE *stream) {
    return stream->eof;
}

int ferror(FILE *stream) {
    return stream->error;
}

void clearerr(FILE *stream) {
    stream->eof = false;
    stream->error = false;
}
