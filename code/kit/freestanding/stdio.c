/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>

enum { console_capacity = 512 };

static int write_console(const char *text, size_t count) {
    if (!anomalous_rite_valid_text(text, count))
        return EOF;
    return anomalous_rite_console_write(text) == (int64_t)count ? (int)count : EOF;
}

int putchar(int value) {
    unsigned char byte = (unsigned char)value;
    char text[2] = {(char)byte, 0};
    return write_console(text, 1) == 1 ? byte : EOF;
}

int puts(const char *text) {
    char line[console_capacity];
    size_t count = 0;
    while (*text) {
        if (count == sizeof line - 2)
            return EOF;
        line[count++] = *text++;
    }
    line[count++] = '\n';
    line[count] = 0;
    return write_console(line, count);
}

int vsnprintf(char *out, size_t size, const char *format, va_list args) {
    /* Count even the bytes that do not fit. Reserve room for the final
     * terminator, and never dereference the pointer for a sizing call. */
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
                goto invalid;
        }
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
            goto invalid;
    }
    if (size)
        out[count < room ? count : room] = 0;
    return count <= INT_MAX ? (int)count : EOF;

invalid:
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

int vprintf(const char *format, va_list args) {
    char text[console_capacity];
    int count = vsnprintf(text, sizeof text, format, args);
    if (count <= 0)
        return count;
    /* The rite accepts a terminated string. Never send a truncated prefix. */
    if ((size_t)count >= sizeof text)
        return EOF;
    return write_console(text, (size_t)count);
}

int printf(const char *format, ...) {
    va_list args;
    va_start(args, format);
    int result = vprintf(format, args);
    va_end(args);
    return result;
}
