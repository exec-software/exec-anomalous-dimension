<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0068 · Read decimal and hexadecimal floating-point values

Accepted on 2026-12-30. Extends [the floating-point profile](0065-x87-sse2.md)
and [floating-point output](0067-floating-format.md).

## Problem

A program reading measurements needs to distinguish an invalid field,
a valid zero and an out-of-range result. A conversion through a wider
floating-point format can round a value twice near a binary32 midpoint.
Input length can also exceed the 4 KiB stack of a large-layout task.

## Decision

Provide `strtof`, `strtod` and `atof` in the x87/SSE2 build of the C and
C++ standard library. Use the C locale, a single period for the radix
point and nearest-even rounding. Scan the sign, decimal or hexadecimal
significand and any complete exponent. A missing exponent digit leaves
the marker unconsumed. On no conversion, return positive zero and point
the end pointer at the original text. Preserve the sign of a parsed zero.

Accept case-insensitive infinity and NaN tokens. Consume a NaN tag only
with a closing parenthesis and zero or more ASCII letters, digits or
underscores. A complete decimal, octal or hexadecimal integer tag uses
the low payload bits of the unsigned conversion. Other tags produce a
quiet NaN without a custom payload.

Represent the significand as an integer. Split each decimal exponent
into a power of five and a binary shift. Normalize the resulting ratio,
extract the destination's significant bits and use the exact remainder
to round once. Preserve any nonzero discarded tail as a sticky bit.
Even a binary64 midpoint has fewer than 800 significant decimal digits.
At the small end its coefficient is bounded by 2⁵⁴ × 5¹⁰⁷⁵. Near the
upper end the entire integer has at most 309 digits. Retain 800 decimal
digits or 16 hexadecimal digits and continue scanning to the true end.

The two 84-limb integers each use 336 bytes for their digits. The longest
retained decimal coefficient occupies at most 2,658 bits and the largest
denominator is 5¹¹²³. Alignment and division need one additional bit.
The algorithm uses no heap storage and its stack use is independent of
the length of the input.

## Tradeoffs

Overflow returns signed infinity and sets `ERANGE`. Set `ERANGE` for
inexact tiny results, including underflow to signed zero. Exact subnormals
preserve the caller's error cell. Test tininess after precision rounding
with an unbounded exponent. The final quarter-step below the first normal
rounds to normal even at that precision.

Conversion takes more integer operations than a fast path for short
numbers. The profile does not provide `strtold`, alternate locales or
rounding controlled by the caller's floating-point environment.

## Verification

Run `make cc-fp-parse` with the floating-point loader or
`./code/tests/cc-fp-parse.sh --link-only` with the installed large binding.
Compare both result encodings, end pointers and errno with Linux on
20,093 inputs. Include 12,000-digit tails, compensating exponents,
special values and representable inputs for `atof`. Two launches compare
the C and C++ interfaces. Run `make cc-statistics` for file-based input.

Use exact expectations for two cases where local glibc 2.39 discards
low bits. For either sign, `0x1.000001p-150` has magnitude just above
half the smallest binary32 subnormal. Its nearest result is the smallest
subnormal, while that glibc hexadecimal conversion returned zero. The
same value in decimal agrees with the target. Also test exact decimal
values one, three, five and seven quarter-steps below the first normal
in both precisions and signs. At five quarter-steps glibc returned the
second-largest subnormal instead of the nearest, largest subnormal.
At three and seven it missed the range error. Compute the expected
distance from the first normal in units of the smallest subnormal.
