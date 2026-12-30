<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0036 · Exercise the archived HAG registry from C++

Accepted on 2026-12-28. Extends [HAG Info](0023-hag-info-vessel.md)
and [standard streams](0035-standard-streams.md).

## Problem

The HAG Info port reports a captured device. A separate compatibility
check should exercise the archived runtime's actual driver selection,
including calls across the C and C++ boundary, without requiring
hardware access or the rest of the unfinished runtime.

## Decision

Extract `legacy/hag/driver/registry.c` and its public dependencies from
HAG revision `93c464c6`. Compile the unmodified C file into a static
library and link it by name. The source includes a missing private
instance header and uses none of its declarations. Place an empty
compatibility header after the real headers for that library alone.

Use a C++ frontend with fixed-lifetime registrations, checked
single-threaded lock functions and test probe callbacks. Take one
six-byte record from standard input. Verify that failed probes,
absent callbacks, a late tie and a seventeenth registration cannot
replace the correct result. Check the arguments received by each
probe and verify that the lock is held during selection.

## Tradeoffs

The callbacks model scores for supplied metadata. The descriptor
argument contains a fixture label. This check covers neither real
GPU execution nor thread synchronization. It requires no new OS
permissions. The C source and licence remain in the upstream project.

## Verification

Run `make cc-hag-registry` with the [integration prerequisites](../integrations.md#cross-compile-the-hag-driver-registry).
Compare AMD, Intel, fallback and repeated AMD selection against a hosted
build. Verify a silent exit of 2 for short, oversized, invalid-minor,
invalid-vendor, empty and missing input. Resolve `hagDriverFind` to its
source file from the final guest address.
