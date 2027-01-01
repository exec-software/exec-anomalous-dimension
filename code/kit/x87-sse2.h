/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#pragma once

#if !defined(__SSE2__) || __LDBL_MANT_DIG__ != 64 || defined(__AVX__)
#error "Expected the Anomalous x87/SSE2 target"
#endif
#define __ANOMALOUS_X87_SSE2__ 1

/* A local absolute symbol survives partial links without allocating bytes,
 * colliding with other objects or changing archive member selection. */
__asm__(".local __dimension_x87_sse2\n.set __dimension_x87_sse2, 1");
