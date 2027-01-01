/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * A vessel has one text console. Each nonempty console write uses one rite and
 * accepts up to 511 NUL-free UTF-8 bytes, including the newline from puts.
 * Formatting supports %% c s d i u x X, decimal field widths, integer
 * zero padding and integer lengths l, ll and z. The x87/SSE2 profile
 * adds f F e E g G for double with decimal widths and precision.
 * Formatting errors return EOF. A failed fwrite returns zero elements
 * and sets the stream error.
 */
#ifndef ANOMALOUS_FREESTANDING_STDIO_H
#define ANOMALOUS_FREESTANDING_STDIO_H

#include <stdarg.h>
#include <stddef.h>

#define EOF (-1)
#define FOPEN_MAX 4
#define SEEK_SET 0
#define SEEK_CUR 1
#define SEEK_END 2

/* The name "input" denotes the optional standard input snapshot.
 * Startup-enabled tasks can also open explicitly named, read-only files.
 * Modes r and rb both expose exact bytes. Each open has its own cursor.
 * With --startup --expanded --writable one explicit output can also be
 * opened for writing. tmpfile creates a private 64 KiB update stream. */
typedef struct anomalous_file FILE;

#ifdef __cplusplus
extern "C" {
#endif

/* Standard input and descriptor 0 share one cursor. Standard output and
 * error normally write to the same unbuffered console. --stdout-file
 * redirects stdout and descriptor 1 to a single binary result. */
FILE *anomalous_standard_input(void);
FILE *anomalous_standard_output(void);
FILE *anomalous_standard_error(void);
#define stdin (anomalous_standard_input())
#define stdout (anomalous_standard_output())
#define stderr (anomalous_standard_error())

FILE *fopen(const char *name, const char *mode);
FILE *tmpfile(void);
int fclose(FILE *stream);
int fileno(FILE *stream);
size_t fread(void *out, size_t size, size_t count, FILE *stream);
int fgetc(FILE *stream);
int getc(FILE *stream);
char *fgets(char *out, int size, FILE *stream);
int fseek(FILE *stream, long offset, int origin);
long ftell(FILE *stream);
void rewind(FILE *stream);
int feof(FILE *stream);
int ferror(FILE *stream);
void clearerr(FILE *stream);

int getchar(void);
int fflush(FILE *stream);
size_t fwrite(const void *data, size_t size, size_t count, FILE *stream);
int fputc(int value, FILE *stream);
int putc(int value, FILE *stream);
int fputs(const char *text, FILE *stream);
int fprintf(FILE *stream, const char *format, ...) __attribute__((format(printf, 2, 3)));
int vfprintf(FILE *stream, const char *format, va_list args) __attribute__((format(printf, 2, 0)));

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
