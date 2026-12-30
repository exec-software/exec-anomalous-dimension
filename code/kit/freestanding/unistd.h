/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * A nonempty stdout or stderr write is one complete NUL-free UTF-8 console
 * record of at most 511 bytes. The input needs no terminator.
 */
#ifndef ANOMALOUS_FREESTANDING_UNISTD_H
#define ANOMALOUS_FREESTANDING_UNISTD_H

#include <sys/types.h>

#define STDIN_FILENO 0
#define STDOUT_FILENO 1
#define STDERR_FILENO 2

#ifdef __cplusplus
extern "C" {
#endif

ssize_t read(int descriptor, void *buffer, size_t count);
ssize_t write(int descriptor, const void *buffer, size_t count);

#ifdef __cplusplus
}
#endif
#endif
