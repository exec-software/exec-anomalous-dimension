/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Target configuration for the optional freestanding libstdc++ headers.
 * Anomalous has no glibc feature macros, POSIX threads or Linux ABI.
 */
#if !defined(__ANOMALOUS__) || __STDC_HOSTED__
#error "This configuration is only for the freestanding Anomalous target"
#endif
