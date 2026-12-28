/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * A vessel has one text console. Each nonempty write uses one rite and
 * accepts up to 511 NUL-free UTF-8 bytes, including the newline from puts.
 * Formatting supports %% c s d i u x X, decimal field widths, integer
 * zero padding and integer lengths l, ll and z. Errors return EOF.
 */
#ifndef ANOMALOUS_FREESTANDING_STDIO_H
#define ANOMALOUS_FREESTANDING_STDIO_H

#include <stdarg.h>
#include <stddef.h>

#define EOF (-1)

#ifdef __cplusplus
extern "C" {
#endif

int putchar(int value);
int puts(const char *text);
int printf(const char *format, ...) __attribute__((format(printf, 1, 2)));
int vprintf(const char *format, va_list args) __attribute__((format(printf, 1, 0)));
int snprintf(char *out, size_t size, const char *format, ...) __attribute__((format(printf, 3, 4)));
int vsnprintf(char *out, size_t size, const char *format, va_list args) __attribute__((format(printf, 3, 0)));

#ifdef __cplusplus
}
#endif
#endif
