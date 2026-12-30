<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0057 · Check C23 and C++23 features through a mixed application

Accepted on 2026-12-29. Builds on [the Clang driver](0025-clang-vessel-builds.md)
and [the expanded loader](0056-expanded-console.md).

## Problem

The installed Clang 18.1.3 accepts C23 mode and reports a C23 version
macro, yet it rejects an object declared with `constexpr` in C. Version
macros alone cannot establish that an application will compile. Selecting
another Clang distribution also raises a practical question about which
target headers and libraries the resulting program uses.

## Decision

Add `make cc-standards` as an optional application check. Exercise a C23
`constexpr` threshold and a C++23 `if consteval` conversion across C linkage.
Build both translation units for Linux and for Anomalous. Check target
macros, the absence of unresolved imports and dynamic loading, and the
exact output and successful exit on each system.

Use the existing `NIL_CLANG` selection throughout the build, including the
final link that compiles runtime sources. Keep the default toolchain
selection unchanged. Use the same freestanding headers, Ny entry and
NIL runtime as other Dimension applications.

## Tradeoffs

The check needs a compiler implementing the selected features. It cannot
qualify an entire language edition or standard library. Developers using
older frontends can still build other applications and run the rest of
the port suite. The kit includes no additional compiler distribution.

## Verification

Set `NIL_CLANG` to a Clang with C23 `constexpr` support. Clang 21.0.0
from the Linux x86-64 NDK toolchain passed this test. Set `ANOMALOUS_ROOT`
to the [expanded OS](../integrations.md#link-a-larger-program), then run
`make cc-standards`. Expect `3 of 5 readings above 21 C` on both targets.
After `./dimension vessel-install`, run
`env -u ANOMALOUS_ROOT ./code/tests/cc-standards.sh --link-only` to
check the offline binding. On Clang 18.1.3 expect a compiler error at
the C declaration.
