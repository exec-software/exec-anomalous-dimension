<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0067 · Format binary64 values on the floating-point console

Accepted on 2026-12-30. Extends [the floating-point ABI](0065-x87-sse2.md).

## Problem

A port can now calculate floating-point results, but a program that prints
them encounters a format error. The large layout has a single 4 KiB stack
page. Printing a result must also work when the allocation arena is full.
Rounding through an intermediate floating-point power of ten would lose
information at ties and at the extremes of binary64.

## Decision

When the linker selects the x87/SSE2 profile, accept `f`, `e`, `g` and
their uppercase forms in the existing printf family. Read a promoted
`double` with the target variadic ABI. Accept an optional lowercase `l`,
a literal decimal width, zero padding and a literal precision. An empty
precision after the decimal point means zero. The default precision is
six. For general notation, precision zero requests one significant digit.

Decode the binary64 sign, biased exponent and fraction directly. For a
negative binary exponent of magnitude k, multiply the significand by
5 to the power k and move the decimal point left by k places. Positive
exponents multiply by a power of two. The exact integer coefficient
fits in 86 base-billion words, or 344 bytes. Round once to nearest with
ties to even. Choose the general notation style after rounding, then
omit its insignificant fractional zeros. Preserve the sign of zero,
infinity and NaN.

Count every character, write only what fits and skip padding beyond
the buffer in constant time. A sizing call can supply a null destination
with size zero. Lengths beyond `INT_MAX` report `EOVERFLOW`. The existing
511-byte console record limit remains in effect.

## Tradeoffs

Exact integer conversion takes more operations than a shortest-decimal
algorithm. It needs neither heap storage nor a precision-sized stack
buffer. It always uses the C locale and nearest-even rounding, independent
of the caller's floating-point control registers. Hexadecimal floats,
long double, dynamic precision or width, alternate form, explicit sign
flags and left alignment remain unsupported. Unsupported conversions
report `EINVAL`. The general-register build keeps its original formatter.

## Verification

Run `./code/tests/cc-fp-format.sh --link-only` with the installed large
binding. It compares the target formatter with Linux on 20,000 generated
bit patterns plus signed zero, subnormals, infinities, NaNs, finite
extremes, ties and notation changes. It checks truncation, sizing,
rejected conversions, the integer-only build and lengths near `INT_MAX`.

Run the script without arguments with the floating-point OS checkout
to compare two large-layout launches with Linux. The report exercises
printf, fprintf, vfprintf, snprintf and vsnprintf and exhausts both
register classes in a mixed variadic call.
