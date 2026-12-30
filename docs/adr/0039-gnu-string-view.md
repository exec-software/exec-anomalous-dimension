<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0039 · Use GNU string views for bounded text input

Accepted on 2026-12-28. Extends [the optional GNU headers](0026-vessel-standard-library.md)
and [large console programs](0038-large-console-layout.md).

## Problem

A reader can split a counted input into fields with `std::string_view`
without allocating a separate string for each field. The GNU 13 and 14
Linux configurations select wide-character functions from the host C
library. Even a narrow view can pull in that dependency. Checked access
also needs a definition of `std::terminate` when exceptions are disabled.

## Decision

In the optional GNU include path, load the installed `bits/c++config.h`
first, then clear `_GLIBCXX_USE_WCHAR_T` for those two releases. Use
GNU's own character traits and view implementation. Keep both the wrapper
and vendor configuration in system-inclusive dependency files.

Supply `std::terminate()` as a separately selectable library function.
It calls the Ny failure routine, writes `C++ vessel terminated` and
exits 70. The loader retires the task and can launch another program.

## Tradeoffs

The wrapper depends on a GNU configuration macro. Qualify new releases
before extending it. This supports narrow views without a host C library.
Wide-character I/O, exception handling and custom terminate handlers
remain outside the profile. A view borrows its input, so the example
keeps the buffer live through the last comparison.

## Verification

With GNU 13 or 14 and the large-layout binding installed, run
`./code/tests/cc-string-view.sh --link-only` to compile the reader and a
failing bounds check. With `ANOMALOUS_ROOT` set to the matching checkout,
run `make cc-string-view`. One boot checks the exact diagnostic and exit
code for `at(size())`, then compares seven runs with the hosted program,
including 6,144 and 6,145 bytes, malformed records and embedded NUL.
