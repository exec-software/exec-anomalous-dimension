/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Only launch snapshots and the explicitly granted output can be opened.
 * O_CREAT accepts a mode argument, but a private file has no access bits.
 * Descriptors never survive task exit or pass to another program.
 */
#ifndef ANOMALOUS_FREESTANDING_FCNTL_H
#define ANOMALOUS_FREESTANDING_FCNTL_H

#include <sys/types.h>

#define O_RDONLY  0
#define O_WRONLY  1
#define O_RDWR    2
#define O_ACCMODE 3
#define O_CREAT   0100
#define O_EXCL    0200
#define O_TRUNC   01000
#define O_APPEND  02000
#define O_CLOEXEC 02000000

#ifdef __cplusplus
extern "C" {
#endif

int open(const char *path, int flags, ...);

#ifdef __cplusplus
}
#endif
#endif
