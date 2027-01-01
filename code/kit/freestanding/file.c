/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "file_internal.h"
#include <fcntl.h>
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

enum { first_file = STDERR_FILENO + 1 };
static FILE streams[FOPEN_MAX];

FILE *__dimension_file_slot(int descriptor) {
    if (descriptor < first_file || descriptor >= first_file + FOPEN_MAX)
        return NULL;
    FILE *stream = &streams[descriptor - first_file];
    return stream->data ? stream : NULL;
}

static FILE *lookup(int descriptor) {
    switch (descriptor) {
        case STDIN_FILENO: return stdin;
        case STDOUT_FILENO: return stdout;
        case STDERR_FILENO: return stderr;
        default: return __dimension_file_slot(descriptor);
    }
}

int fileno(FILE *stream) {
    if (stream && !stream->closed) {
        if (stream == stdin)
            return STDIN_FILENO;
        if (stream == stdout)
            return STDOUT_FILENO;
        if (stream == stderr)
            return STDERR_FILENO;
        for (int i = 0; i < FOPEN_MAX; ++i)
            if (stream == &streams[i] && stream->data)
                return first_file + i;
    }
    errno = EBADF;
    return -1;
}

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

static FILE *output_stream(int flags) {
    struct named_output *file = &__dimension_output;
    if ((flags & O_EXCL) && file->exists) {
        errno = EEXIST;
        return NULL;
    }
    if (!file->exists && !(flags & O_CREAT)) {
        errno = ENOENT;
        return NULL;
    }
    FILE *stream = free_stream();
    if (!stream)
        return NULL;
    file->exists = true;
    if (flags & O_TRUNC)
        file->storage.length = 0;
    *stream = (FILE){
        .data = file->storage.bytes, .storage = &file->storage,
        .write_only = (flags & O_ACCMODE) == O_WRONLY,
        .writable = (flags & O_ACCMODE) != O_RDONLY,
        .append = (flags & O_APPEND) != 0
    };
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

    int flags = update ? O_RDWR : operation == 'r' ? O_RDONLY : O_WRONLY;
    if (operation != 'r')
        flags |= O_CREAT | (operation == 'w' ? O_TRUNC : O_APPEND);
    if (exclusive)
        flags |= O_EXCL;
    FILE *stream = output_stream(flags);
    // POSIX open starts at zero even when each write appends. The stdio
    // append-only mode also starts its reported position at the end.
    if (stream && operation == 'a' && !update)
        stream->position = (long)stream->storage->length;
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

static const unsigned char *find_snapshot(const char *name, size_t *length) {
#ifdef ANOMALOUS_STARTUP
    return __dimension_file(name, length);
#else
    return !strcmp(name, "input") ? anomalous_file_input(length) : NULL;
#endif
}

// Let compact stdio readers discard open's flag and descriptor handling.
static inline FILE *snapshot_stream(const unsigned char *data, size_t length) {
    FILE *stream = free_stream();
    if (stream)
        *stream = (FILE){.data = data, .length = length};
    return stream;
}

int open(const char *path, int flags, ...) {
    if (!path || !*path) {
        errno = path ? ENOENT : EFAULT;
        return -1;
    }
    int access = flags & O_ACCMODE;
    if ((flags & ~(O_ACCMODE | O_APPEND | O_CLOEXEC | O_CREAT | O_EXCL | O_TRUNC)) ||
        access == O_ACCMODE || ((flags & O_EXCL) && !(flags & O_CREAT)) ||
        ((flags & O_TRUNC) && access == O_RDONLY)) {
        errno = EINVAL;
        return -1;
    }
    FILE *stream;
#ifdef ANOMALOUS_WRITABLE
    if (__dimension_output.name && !strcmp(path, __dimension_output.name))
        stream = output_stream(flags);
    else
#endif
    if (access == O_RDONLY) {
        size_t length;
        const unsigned char *data = find_snapshot(path, &length);
        if (!data) {
            errno = flags & O_CREAT ? EROFS : ENOENT;
            return -1;
        }
        if (flags & O_EXCL) {
            errno = EEXIST;
            return -1;
        }
        stream = snapshot_stream(data, length);
    } else {
        errno = EROFS;
        return -1;
    }
    return stream ? first_file + (int)(stream - streams) : -1;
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
    const unsigned char *data = find_snapshot(name, &length);
    if (!data)
        goto failed;
    return snapshot_stream(data, length);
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

int close(int descriptor) {
    return fclose(lookup(descriptor));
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
    FILE *stream = descriptor == STDIN_FILENO ? stdin : __dimension_file_slot(descriptor);
    if (!stream || !readable(stream)) {
        errno = EBADF;
        return -1;
    }
    if (count && !buffer) {
        errno = EFAULT;
        return -1;
    }
    // Snapshots, writable outputs and temporary files are bounded by 64 KiB.
    return (ssize_t)fread(buffer, 1, count, stream);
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

off_t lseek(int descriptor, off_t offset, int origin) {
    FILE *stream = lookup(descriptor);
    if (!stream) {
        errno = EBADF;
        return -1;
    }
    return fseek(stream, offset, origin) ? -1 : stream->position;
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
