<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0066 · Provide scalar math for C and C++ console programs

Accepted on 2026-12-30. Extends [the x87 and SSE2 profile](0065-x87-sse2.md).

## Problem

Programs using the floating-point ABI can exchange arguments and return
values, but a request for a square root or a rounded result can still
produce a call to an unavailable host library. A port also needs to
distinguish NaNs, infinities, subnormal values and signed zeros.

## Decision

Provide `<math.h>` and both `<cmath>` profiles for `--x87-sse2` objects.
Use Clang classification and comparison primitives, which evaluate each
argument once. Export `fabs`, `copysign`, `sqrt`, `floor`, `ceil`, `trunc`,
`round`, `fmin` and `fmax` for float, double and long double. C++ overloads
promote integer arguments to double and retain the wider floating type
for mixed calls. The runtime selects the functions used by each program.

Use the native SSE2 or x87 square root instruction in the result format.
For negative nonzero arguments set the task's `errno` to `EDOM` and return
a NaN. Preserve the sign of a zero argument. For rounding, widen exactly
to x87 extended precision. At and above 2⁶³, every finite magnitude in
these formats is integral. Below that threshold the truncated magnitude
fits in a signed 64-bit integer. Use the exact remainder to choose the
result, including halfway cases away from zero for `round`.

A lone quiet NaN in `fmin` or `fmax` yields the other operand. A signaling
NaN yields a quiet NaN. For opposite signed zeros choose negative zero
for the minimum and positive zero for the maximum.

## Tradeoffs

The implementation depends on the x86-64 scalar formats and the profile's
initial floating-point environment. It reports domain errors through
`MATH_ERRNO`. It does not expose floating-point exception control, guarantee
NaN payloads, or implement transcendental functions. Linux libraries may
choose either sign for a minimum or maximum of opposite signed zeros.
Test that specific console contract separately.

## Verification

Run `make cc-math` with an x87/SSE2 SDK and console loader checkout. Set
`ANOMALOUS_TEST_GXX=1` to compare the GNU and default C++ executables.
With a large binding installed, `./code/tests/cc-math.sh --link-only`
runs the Linux comparison and offline links without a boot.

The Linux check prefixes the symbols of the freestanding object and calls
its 27 functions alongside libm. Check errno and the value bits of each
format on boundary values and 150,000 sampled pairs. Ignore x87 padding
bytes and compare NaNs by class. Two guest launches check C macro evaluation,
C++ mixed-type overloads, squares and roots, signed zeros, NaNs, domain
errors and a sum of 1,000 rounded square roots against the hosted result.
