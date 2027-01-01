/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Each single-threaded vessel starts with a fresh zeroed error cell.
 */
#ifndef ANOMALOUS_FREESTANDING_ERRNO_H
#define ANOMALOUS_FREESTANDING_ERRNO_H

#define ENOENT 2
#define EIO 5
#define EBADF 9
#define EACCES 13
#define EFAULT 14
#define EEXIST 17
#define EINVAL 22
#define EMFILE 24
#define ENOSPC 28
#define ESPIPE 29
#define EROFS 30
#define EDOM 33
#define ERANGE 34
#define ENOSYS 38
#define EOVERFLOW 75
#define EILSEQ 84
#define EMSGSIZE 90

#ifdef __cplusplus
extern "C" int *anomalous_errno_location(void) noexcept;
#else
int *anomalous_errno_location(void);
#endif
#define errno (*anomalous_errno_location())

#endif
