<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0042 · Combine GNU containers with Dimension's C++ library

Accepted on 2026-12-28. Extends [CMake](0032-cmake-vessel-builds.md),
[Make](0037-gnu-make-driver.md) and [GNU vectors](0041-gnu-vector.md).

## Problem

Enabling GNU containers used to hide the kit's working `<cstdio>` and
`<charconv>` behind headers requiring a hosted C library. Projects also
had to export two GNU paths for every compiler invocation. Passing the
selection as part of CMake's compiler identity left stale arguments
after a change in an existing build directory.

## Decision

Reuse Dimension's stream declarations, integer conversions and error
conditions in the GNU profile. Augment the vendor's freestanding
`<cstdlib>` with the kit's C facilities. Keep the vendor's `<new>` and
declare the runtime's sized deletes when Clang omits those declarations.
Leave compiler feature macros and automatic delete selection unchanged.

Accept `--libstdc++` immediately after `c++ --make`. A mixed build
selects these headers only for C++ sources. In CMake, use
`ANOMALOUS_GNU_HEADERS` in the C++ compile, preprocess and assembly
recipes. Propagate the choice to compiler checks. Leave the C command
and final link unchanged. Explicit GNU root variables still select the
profile process-wide for compatibility with existing builds.

## Tradeoffs

The wrappers expose the same bounded streams and integer-only
`charconv` operations as the default kit. GNU declarations alone cannot
provide a service that the vessel runtime lacks. In particular, this
does not introduce hosted process control, exceptions or system errors
outside the [supported conditions](0030-integer-ranges.md).
Make tracks file dependencies. Use a clean build when changing compiler
arguments with Make.

## Verification

Use GNU 13 or 14 and the large-layout binding. Run `make cc-gnu-projects`.
It checks both header orders, explicit sized deletion, C and C++ library
interfaces, a mixed Make build, a CMake vector compile check and direct
links. CMake switches the option on, off and on in one build directory.
Check each generated compile command and compare the counter and
percentile executables with their direct builds.
