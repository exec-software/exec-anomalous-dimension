<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0030 · Parse bounded integer ranges in C++

Accepted on 2026-12-28. Builds on [integer conversion](0028-integer-conversions.md)
and [launch input](0029-launch-input.md).

## Problem

A block from `fread` can end at any byte. The C string conversions expect
a terminator, can skip whitespace and report range failures through
`errno`. A C++ program reading a document needs the exact end of each
field and must distinguish invalid text from a value outside its type.
The GNU 13 `<charconv>` header requires a hosted configuration.

## Decision

Provide the integer overloads of `std::from_chars` and `std::to_chars`
in the kit's default `<charconv>` for C++17 and later. Support constant
evaluation, C++20 result equality and the experimental C++26 result
truth test. Define the vessel's `std::errc` values in `<system_error>`.
No locale, allocation, exception or global error state is needed.

Read only the supplied range. Accumulate an unsigned magnitude against
the destination's positive or negative limit. On overflow, scan the
remaining digits before returning the end pointer. Assign the result only
on success. For output, write digits directly to the supplied buffer,
then reverse them in place. Leave space for a terminator at the call site
when passing the result to a C string function.

Provide the twelve C locale byte classifiers and two case conversions as
addressable C functions. Expose the same functions through `<cctype>`.
Use the existing section-selecting link to keep unused functions out of
the image.

## Tradeoffs

This small implementation targets the eleven ordinary integer types
from `char` through `unsigned long long`, with bases 2 through 36. It
provides neither floating-point conversions nor a general error category
or exception facility. The optional GNU profile keeps its own C++ headers.
Byte classification uses ASCII. Values above 127 do not participate in
case conversion. The caller must pass EOF or an unsigned byte.

## Verification

Run `make cc` for all byte values and EOF. Run `make cc-charconv` for
constant evaluation and differential checks against hosted C++ using
the cross-compiled object. The test puts the last input byte immediately
before a protected page, compares error conditions, pointers and values,
and checks sentinels around the output range. Run `make cc-input` against
the [snapshot-enabled OS](../integrations.md#supply-a-file-to-one-launch)
to exercise valid, overflowing, malformed and missing documents in one boot.
