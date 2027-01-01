/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Console writes are individual NUL-free UTF-8 records of at most 511
 * bytes. With --stdout-file, descriptor 1 writes arbitrary bytes to the
 * same bounded file as stdout. Neither path requires a terminator.
 */
#ifndef ANOMALOUS_FREESTANDING_UNISTD_H
#define ANOMALOUS_FREESTANDING_UNISTD_H

#include <sys/types.h>

#define STDIN_FILENO 0
#define STDOUT_FILENO 1
#define STDERR_FILENO 2

#define SEEK_SET 0
#define SEEK_CUR 1
#define SEEK_END 2

#ifdef __cplusplus
extern "C" {
#endif

int close(int descriptor);
off_t lseek(int descriptor, off_t offset, int origin);
ssize_t read(int descriptor, void *buffer, size_t count);
ssize_t write(int descriptor, const void *buffer, size_t count);

#ifdef __cplusplus
}
#endif
#endif
