/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Anomalous static Darwin fixture, C11 declarations only. The target supplies
 * the external name prefix. No host headers or system libraries are needed.
 */
#ifndef ANOMALOUS_INTEROP_DARWIN_OPEN_H
#define ANOMALOUS_INTEROP_DARWIN_OPEN_H

#if !defined(__APPLE__) || !defined(__MACH__) || !defined(__x86_64__) || !defined(__LP64__)
#error "Anomalous Darwin interop requires the x86-64 Darwin LP64 target"
#endif

/* One signed 64-bit result, a 32-bit descriptor and a 64-bit byte count. */
extern long write(int fd, const void *buffer, unsigned long count);

/* The single guest thread owns this 32-bit cell until it exits. */
extern int *__error(void);

_Noreturn void _exit(int status);

#endif
