/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#pragma once
/* Private LP64 format macros used by libunwind's diagnostics. */
#ifndef ANOMALOUS_UNWIND_INTTYPES_H
#define ANOMALOUS_UNWIND_INTTYPES_H
#include <stdint.h>
#define PRId64 __INT64_FMTd__
#define PRIdPTR __INTPTR_FMTd__
#define PRIu64 __UINT64_FMTu__
#define PRIu8 __UINT8_FMTu__
#define PRIuPTR __UINTPTR_FMTu__
#define PRIx64 __UINT64_FMTx__
#define PRIxPTR __UINTPTR_FMTx__
#endif
