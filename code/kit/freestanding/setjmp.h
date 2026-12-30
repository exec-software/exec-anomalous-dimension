/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * A jump can return only to an active caller in this task. It never
 * unwinds destructors or transfers control across the Ny entry point.
 */
#ifndef ANOMALOUS_FREESTANDING_SETJMP_H
#define ANOMALOUS_FREESTANDING_SETJMP_H

/* Six x86-64 System V nonvolatile registers, the caller's stack pointer
 * and the continuation address. Keep in step with setjmp.S. */
typedef struct { unsigned long __slots[8]; } jmp_buf[1];

#ifdef __cplusplus
extern "C" {
#define ANOMALOUS_JUMP_NOEXCEPT noexcept
#else
#define ANOMALOUS_JUMP_NOEXCEPT
#endif

int __anomalous_setjmp(jmp_buf env) ANOMALOUS_JUMP_NOEXCEPT __attribute__((__returns_twice__));
void longjmp(jmp_buf env, int value) ANOMALOUS_JUMP_NOEXCEPT __attribute__((__noreturn__));
#define setjmp(env) __anomalous_setjmp(env)

#undef ANOMALOUS_JUMP_NOEXCEPT
#ifdef __cplusplus
}
#endif
#endif
