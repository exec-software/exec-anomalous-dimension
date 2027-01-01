<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0081 · Run upstream C++ suites with the console output streams

Accepted on 2027-01-01. Extends [standard streams](0035-standard-streams.md)
and [GNU strings](0061-gnu-strings.md).

## Problem

The existing NIL binding example uses the compiler's original header
with a Dimension-specific caller. To run the upstream inline assembly and
Windows target contracts, we also need the C++ operations their own
test runners use for reports and diagnostics. The GNU freestanding
headers omit hosted streams. The console accepts only complete text
records and space in each guest is limited.

## Decision

Provide one narrow `std::basic_ostream` specialization through `<iosfwd>`,
`<ostream>` and `<iostream>`. Use the same definition across GNU and
bundled translation units. Constant initialization and C++17 inline
variables give every translation unit access to the same stream state.
Look up the underlying standard C stream on each operation. Route
`cout` to standard output and `cerr` and `clog` to standard error.

Convert integers with the kit's existing `to_chars`. Pass counted text
to `fwrite`, including GNU string and string view lengths. Preserve
the C console's whole-record validation. Keep the C++ failure state
until the caller explicitly clears it. Reject unsupported arithmetic
and pointer conversions at compile time.

For each pinned NIL suite, compare the original hosted report with
a plain guest and two [instrumented guests](0075-stack-usage.md).
Leave the inline assembly program unchanged. The freestanding compiler
requires an explicit success return in the Windows target test. Apply
that one-line change only to the staged guest copy.

## Tradeoffs

One nonempty insertion consumes one of the task's 15 records. Each
record is limited to 511 bytes of NUL-free UTF-8. The C and C++ APIs
preserve write order without buffering or allocating during shutdown.
The streams cover narrow console output only. They do not provide
hosted stream buffers, locales, input, floating formatting, exception
masks or general format manipulators. The two complete test programs
exercise compiler components. Running these programs does not establish
that the whole NIL compiler runs on Anomalous.

## Verification

Use the [integration guide](../integrations.md#run-the-nil-compiler-contract-tests).
Run `make cc-ostream cc-nil-contracts` with Clang 18 and GNU 13 or
Clang 21 and GNU 14. Check mixed-header identity across an archive,
integer extrema, malformed UTF-8, embedded NUL, the 511-byte limit,
sticky errors, recovery and task reuse. Both upstream suites must match
Linux on all six guest launches. The parser checks include a 65,536-byte
valid input and an oversized rejection. The Windows suite checks target
matching for four CPU families. Inspect the printed stack depths as
lower bounds for the instrumented runs. Both scripts also accept
`--link-only` for offline package validation.
