/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "file_internal.h"
#include <limits.h>
#include <stdckdint.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

#ifdef __ANOMALOUS_X87_SSE2__
#include "float_format.h"
#endif

enum { console_capacity = 512 };

int fflush(FILE *stream) {
#ifdef ANOMALOUS_WRITABLE
    if (stream && stream->writable && !stream->closed)
        return 0;
#endif
    if (stream && (!stream->descriptor || stream->closed))
        return file_error(stream, EBADF);
    return 0;
}

static int write_text(FILE *stream, const char *text, size_t bytes) {
#ifdef ANOMALOUS_WRITABLE
    if (stream->storage)
        return __dimension_store(stream, text, bytes);
#endif
    if (!stream->descriptor || stream->closed)
        return file_error(stream, EBADF);
    int written = anomalous_console_record(text, bytes);
    if (written == EOF)
        stream->error = true;
    return written;
}

size_t fwrite(const void *data, size_t size, size_t count, FILE *stream) {
    if (!size || !count)
        return 0;
    size_t bytes;
    if (ckd_mul(&bytes, size, count)) {
        file_error(stream, EOVERFLOW);
        return 0;
    }
#ifdef ANOMALOUS_WRITABLE
    if (stream->storage)
        return __dimension_store(stream, data, bytes) == EOF ? 0 : count;
#endif
    if (!stream->descriptor || stream->closed) {
        file_error(stream, EBADF);
        return 0;
    }
    ssize_t written = write(stream->descriptor, data, bytes);
    if (written < 0 || (size_t)written != bytes) {
        file_error(stream, written < 0 ? errno : EIO);
        return 0;
    }
    return count;
}

int fputc(int value, FILE *stream) {
    char text[] = {(char)value, 0};
    return write_text(stream, text, 1) == 1 ? (unsigned char)value : EOF;
}

int putc(int value, FILE *stream) {
    return fputc(value, stream);
}

int putchar(int value) {
    return fputc(value, stdout);
}

int fputs(const char *text, FILE *stream) {
    return write_text(stream, text, strlen(text));
}

int puts(const char *text) {
#ifdef ANOMALOUS_WRITABLE
    if (stdout->storage)
        return fprintf(stdout, "%s\n", text);
#endif
    char line[console_capacity];
    size_t count = 0;
    while (*text) {
        if (count == sizeof line - 2)
            return file_error(stdout, EMSGSIZE);
        line[count++] = *text++;
    }
    line[count++] = '\n';
    line[count] = 0;
    return write_text(stdout, line, count);
}

int vsnprintf(char *out, size_t size, const char *format, va_list args) {
    /* Count even the bytes that do not fit. Reserve room for the final
     * terminator, and never dereference the pointer for a sizing call. */
    int error = EINVAL;
    size_t room = size ? size - 1 : 0;
    size_t count = 0;
    while (*format) {
        char field = *format++;
        if (field != '%' || *format == '%') {
            if (field == '%')
                ++format;
            if (count < room)
                out[count] = field;
            ++count;
            continue;
        }

        bool zero = *format == '0';
        size_t width = 0;
        while (*format >= '0' && *format <= '9') {
            width = width * 10 + (*format++ - '0');
            if (width > INT_MAX)
                goto overflow;
        }
#ifdef __ANOMALOUS_X87_SSE2__
        bool explicit_precision = *format == '.';
        size_t precision = 6;
        if (explicit_precision) {
            ++format;
            precision = 0;
            while (*format >= '0' && *format <= '9') {
                precision = precision * 10 + (*format++ - '0');
                if (precision > INT_MAX)
                    goto overflow;
            }
        }
        bool single_l = *format == 'l';
#endif
        enum { normal, wide, widest } length = normal;
        if (*format == 'l' || *format == 'z') {
            /* On this target size_t is unsigned long. */
            length = wide;
            if (*format++ == 'l' && *format == 'l') {
                ++format;
                length = widest;
            }
        }
        field = *format++;
#ifdef __ANOMALOUS_X87_SSE2__
        if (field == 'f' || field == 'F' || field == 'e' || field == 'E' || field == 'g' || field == 'G') {
            if (length != normal && !(length == wide && single_l))
                goto invalid;
            count = fp_format(out, room, count, va_arg(args, double), field, precision, width, zero);
            if (count > INT_MAX)
                goto overflow;
            continue;
        }
        if (explicit_precision)
            goto invalid;
#endif
        char digits[21];
        const char *text;
        size_t bytes;
        bool negative = false;
        if (field == 's' || field == 'c') {
            if (length != normal || zero)
                goto invalid;
            if (field == 's') {
                text = va_arg(args, const char *);
                bytes = strlen(text);
            } else {
                digits[0] = (char)va_arg(args, int);
                text = digits;
                bytes = 1;
            }
        } else {
            unsigned base = 10;
            if (field == 'x' || field == 'X')
                base = 16;
            else if (field != 'd' && field != 'i' && field != 'u')
                goto invalid;
            uint64_t magnitude;
            if (field == 'd' || field == 'i') {
                int64_t value = length == normal ? va_arg(args, int)
                    : length == wide ? va_arg(args, long) : va_arg(args, long long);
                negative = value < 0;
                /* Work in unsigned arithmetic even for the most negative value. */
                magnitude = negative ? 0 - (uint64_t)value : (uint64_t)value;
            } else {
                magnitude = length == normal ? va_arg(args, unsigned)
                    : length == wide ? va_arg(args, unsigned long) : va_arg(args, unsigned long long);
            }
            char *cursor = digits + sizeof digits;
            do {
                unsigned digit = magnitude % base;
                *--cursor = (char)(digit < 10 ? '0' + digit : (field == 'X' ? 'A' : 'a') + digit - 10);
                magnitude /= base;
            } while (magnitude);
            if (negative && !zero) {
                *--cursor = '-';
                negative = false;
            }
            text = cursor;
            bytes = digits + sizeof digits - cursor;
        }

        /* A negative sign precedes zero padding but follows space padding. */
        if (negative) {
            if (count < room)
                out[count] = '-';
            ++count;
            if (width)
                --width;
        }
        if (width > bytes) {
            size_t end = count + width - bytes;
            while (count < end && count < room)
                out[count++] = zero ? '0' : ' ';
            count = end;
        }
        for (size_t i = 0; i < bytes && count + i < room; ++i)
            out[count + i] = text[i];
        count += bytes;
        if (count > INT_MAX)
            goto overflow;
    }
    if (count > INT_MAX)
        goto overflow;
    if (size)
        out[count < room ? count : room] = 0;
    return (int)count;

overflow:
    error = EOVERFLOW;
invalid:
    errno = error;
    if (size)
        out[0] = 0;
    return EOF;
}

int snprintf(char *out, size_t size, const char *format, ...) {
    va_list args;
    va_start(args, format);
    int result = vsnprintf(out, size, format, args);
    va_end(args);
    return result;
}

int vfprintf(FILE *stream, const char *format, va_list args) {
#ifdef ANOMALOUS_WRITABLE
    if (stream->storage) {
        /* Single-threaded and unbuffered. Keep the staging buffer off the
         * task stack and reject truncation before changing any file bytes. */
        static char formatted[temporary_capacity + 1];
        int count = vsnprintf(formatted, stream->storage->capacity + 1, format, args);
        if (count < 0)
            return file_error(stream, errno);
        return __dimension_store(stream, formatted, (size_t)count);
    }
#endif
    char text[console_capacity];
    int count = vsnprintf(text, sizeof text, format, args);
    if (count < 0)
        return file_error(stream, errno);
    if ((size_t)count >= sizeof text)
        return file_error(stream, EMSGSIZE);
    return write_text(stream, text, (size_t)count);
}

int fprintf(FILE *stream, const char *format, ...) {
    va_list args;
    va_start(args, format);
    int result = vfprintf(stream, format, args);
    va_end(args);
    return result;
}

int vprintf(const char *format, va_list args) {
    return vfprintf(stdout, format, args);
}

int printf(const char *format, ...) {
    va_list args;
    va_start(args, format);
    int result = vprintf(format, args);
    va_end(args);
    return result;
}
