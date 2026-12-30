<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0061 · Build owning strings from the installed GNU headers

Accepted on 2026-12-30. Extends [string views](0039-gnu-string-view.md),
[containers](0041-gnu-vector.md) and [startup arguments](0060-console-startup.md).

## Problem

NIL's binding classifier removes whitespace from a copy of a type, then
extracts and returns an optional string. A view alone cannot represent the
modified text. The stock GNU freestanding profile excludes `<string>`. Its
hosted implementation assumes streams, numeric conversions, exception
support and external definitions from a host C++ runtime.

## Decision

Use the installed GNU 13 or 14 C++11 ABI implementation of `basic_string`
in the optional GNU header profile. Share the allocator declarations and
failure hooks with `vector`. Let the existing vessel operators allocate
heap storage and let the GNU short-string implementation manage inline
storage. The only new failure helper sends logic errors to `std::terminate`.

Prepare private copies of the two implementation headers for each compile.
Keep the license notices, source line numbers, class implementation,
six integer `to_string` overloads and string literals. Omit stream I/O,
host conversions, floating formatting and the extern template block so
each program instantiates its own methods. On GNU 14, select the language
guards for string literals, constexpr searches and C++23
`resize_and_overwrite`. Keep the freestanding configuration everywhere
else. Map dependencies back to the installed originals.

## Tradeoffs

This depends on the structure of two specific GNU releases. An unexpected
layout stops header preparation. Recheck both releases when changing the
filters. The compiler leaves the installed files untouched. Template code
uses space in each executable. Growth can need both old and new storage
at once. Checked failures terminate the task with code 70. The following
launch has a fresh arena.

This checks narrow strings. It leaves wide text, locale, streams,
`std::sto*`, floating `to_string`, the old copy-on-write ABI and host
string hashing outside the supported profile. Exceptions and RTTI remain
disabled. The optional NIL example compiles a pinned header directly. It
does not require a hosted compiler process or NIL checkout inside the guest.

## Verification

Run `make cc-string cc-vector cc-string-view cc-gnu-projects` with GNU 13,
then repeat with the GNU 14 header and configuration roots. The string
test checks compile modes, dependencies, no unresolved imports, Linux
output, repeated arena reuse, exhaustion, impossible lengths and bounds
errors. Run `./code/tests/cc-string.sh --link-only` with an installed
large binding to skip QEMU.

Set `NIL_COMPILER_ROOT` to [the NIL compiler checkout](https://github.com/exec-software/exec-nilf-compiler/tree/c0ad613ec58f245fb6f0c9ba8501db958963803c)
and run `make cc-bindings`. Compare the output and exit of each of eight
launches to Linux. The check includes invalid input, missing arguments
and repeated copies of strings containing 1,536 spaces. Use
`ANOMALOUS_TEST_GXX=1 make verify-package` to exercise the offline build.
