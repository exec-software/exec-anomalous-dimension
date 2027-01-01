/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "file_internal.h"
#include <stdckdint.h>
#include <string.h>
#include <unistd.h>

extern const unsigned char *anomalous_file_input(size_t *length);
#ifdef ANOMALOUS_STARTUP
extern const unsigned char *__dimension_file(const char *name, size_t *length);
#endif

FILE *anomalous_standard_input(void) {
    static FILE input;
    if (!input.data && !input.closed) {
        input.data = anomalous_file_input(&input.length);
        if (!input.data)
            input.data = (const unsigned char *)"";
    }
    return &input;
}

static FILE streams[FOPEN_MAX];

static FILE *free_stream(void) {
    for (FILE *stream = streams; stream != streams + FOPEN_MAX; ++stream) {
        if (!stream->data)
            return stream;
    }
    errno = EMFILE;
    return NULL;
}

#ifdef ANOMALOUS_WRITABLE
FILE *tmpfile(void) {
    /* Index by open stream. Closing and reopening the same slot creates
     * an empty file. No stale bytes can be read, even after a seek. */
    static unsigned char scratch[FOPEN_MAX][temporary_capacity];
    static struct storage buffers[FOPEN_MAX];
    FILE *stream = free_stream();
    if (!stream)
        return NULL;
    size_t slot = (size_t)(stream - streams);
    buffers[slot] = (struct storage){scratch[slot], 0, temporary_capacity};
    *stream = (FILE){.data = scratch[slot], .storage = &buffers[slot], .writable = true};
    return stream;
}

static FILE *open_output(const char *mode) {
    char operation = *mode++;
    if (operation != 'r' && operation != 'w' && operation != 'a')
        goto invalid;
    bool update = *mode == '+';
    if (update)
        ++mode;
    if (*mode == 'b')
        ++mode;
    if (!update && *mode == '+') {
        update = true;
        ++mode;
    }
    bool exclusive = operation == 'w' && *mode == 'x';
    if (exclusive)
        ++mode;
    if (*mode)
        goto invalid;

    struct named_output *file = &__dimension_output;
    if (exclusive && file->exists) {
        errno = EEXIST;
        return NULL;
    }
    if (!file->exists && operation == 'r') {
        errno = ENOENT;
        return NULL;
    }
    FILE *stream = free_stream();
    if (!stream)
        return NULL;
    file->exists = true;
    if (operation == 'w')
        file->storage.length = 0;
    *stream = (FILE){
        .data = file->storage.bytes, .storage = &file->storage,
        .write_only = operation != 'r' && !update,
        .writable = operation != 'r' || update, .append = operation == 'a',
        .position = operation == 'a' && !update ? (long)file->storage.length : 0
    };
    return stream;
invalid:
    errno = EINVAL;
    return NULL;
}
#endif

static inline bool readable(FILE *stream) {
#ifdef ANOMALOUS_WRITABLE
    if (stream->write_only)
        return false;
#endif
    return stream->data != NULL;
}

static inline size_t file_length(FILE *stream) {
#ifdef ANOMALOUS_WRITABLE
    if (stream->storage)
        return stream->storage->length;
#endif
    return stream->length;
}

FILE *fopen(const char *name, const char *mode) {
    int error = EINVAL;
    if (!name || !mode)
        goto failed;
#ifdef ANOMALOUS_WRITABLE
    if (__dimension_output.name && !strcmp(name, __dimension_output.name))
        return open_output(mode);
#endif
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
    size_t length;
#ifdef ANOMALOUS_STARTUP
    const unsigned char *data = __dimension_file(name, &length);
#else
    if (strcmp(name, "input"))
        goto failed;
    const unsigned char *data = anomalous_file_input(&length);
#endif
    if (!data)
        goto failed;
    FILE *stream = free_stream();
    if (stream)
        *stream = (FILE){.data = data, .length = length};
    return stream;
failed:
    errno = error;
    return NULL;
}

int fclose(FILE *stream) {
    if (!stream || stream->closed || (!stream->data && !stream->descriptor)) {
        errno = EBADF;
        return EOF;
    }
    stream->closed = true;
    stream->data = NULL;
    return 0;
}

int getchar(void) {
    return fgetc(stdin);
}

int fgetc(FILE *stream) {
    if (!readable(stream))
        return file_error(stream, EBADF);
    if ((size_t)stream->position >= file_length(stream)) {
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
    if (!readable(stream)) {
        file_error(stream, EBADF);
        return 0;
    }
    size_t bytes;
    if (ckd_mul(&bytes, size, count)) {
        errno = EOVERFLOW;
        stream->error = true;
        return 0;
    }
    size_t start = (size_t)stream->position;
    size_t end = file_length(stream);
    size_t left = start < end ? end - start : 0;
    if (bytes > left) {
        stream->eof = true;
        bytes = left;
    }
    if (bytes)
        memcpy(out, stream->data + start, bytes);
    stream->position += (long)bytes;
    return bytes / size;
}

ssize_t read(int descriptor, void *buffer, size_t count) {
    if (descriptor != STDIN_FILENO || stdin->closed) {
        errno = EBADF;
        return -1;
    }
    if (count && !buffer) {
        errno = EFAULT;
        return -1;
    }
    // No more than one 64 KiB snapshot remains at any position.
    return (ssize_t)fread(buffer, 1, count, stdin);
}

char *fgets(char *out, int size, FILE *stream) {
    if (!readable(stream)) {
        file_error(stream, EBADF);
        return NULL;
    }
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
    if (!stream->data) {
        errno = stream->closed ? EBADF : ESPIPE;
        return -1;
    }
    long base, position;
    switch (origin) {
        case SEEK_SET: base = 0; break;
        case SEEK_CUR: base = stream->position; break;
        case SEEK_END: base = (long)file_length(stream); break;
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
    if (!stream->data) {
        errno = stream->closed ? EBADF : ESPIPE;
        return -1;
    }
    return stream->position;
}

void rewind(FILE *stream) {
    (void)fseek(stream, 0, SEEK_SET);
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
