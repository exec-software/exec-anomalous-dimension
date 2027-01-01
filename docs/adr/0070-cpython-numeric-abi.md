<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0070 · Check the C calling convention with CPython numeric objects

Accepted on 2026-12-30. Extends [the object header comparison](0049-cpython-objects.md)
and [the x87/SSE2 console profile](0065-x87-sse2.md).

## Problem

The existing built-in table and reference-count probes pass pointers and
integers. They cannot detect a misplaced double payload or an incorrect
calling convention for a two-double structure. Checking only a pair of
translation units built for the same target could let a shared layout
mistake go unnoticed.

## Decision

Build one freestanding C reader for the x87/SSE2 ABI. Compile directly
against an isolated copy of CPython 3.12's installed `object.h`, float and
complex headers and their supporting declarations. Reuse the limited API
prelude for the common object prefix, then include the CPython-specific
numeric definitions. Use `NDEBUG` for the inline `PyFloat_AS_DOUBLE`
accessor. Its debug assertion needs interpreter type dispatch. Accept
only records of the expected concrete type supplied by the test caller.

Compare sizes, alignments and offsets before reading payloads. Link the
actual freestanding reader into an ordinary Linux executable with a
caller built against complete `Python.h`. Start the host interpreter with
an isolated configuration and create live objects through
`PyFloat_FromDouble` and `PyComplex_FromDoubles`. Require matching
interpreter, header and library versions. Compare with a fully hosted
Clang build and, when installed, a GCC caller using the same reader.

Link that exact object into the console ELF. Here the caller supplies
only the concrete records and payloads. Across the translation-unit
boundary pass three `Py_complex` pairs and one scalar in the first seven
SSE registers. A further pair cannot fit and must go on the stack. A
final scalar still fits in the eighth register. Return both halves of a
pair in SSE registers. Check every result bit, including negative zero,
subnormals, infinities and quiet NaN payloads.

## Tradeoffs

This test requires a standard release build of CPython 3.12 with its
shared development library and matching headers on Linux. Numeric
records are implementation-specific. The guest contains no interpreter,
Linux library or type dispatch. This does not qualify the stable ABI,
extension loading, the full Python include tree or object lifetimes on
Anomalous. No CPython header enters the shipped SDK.

## Verification

Run `PYTHON_FOR_BUILD=python3.12 make cc-python-numeric` with an x87/SSE2
console checkout. With an installed binding, use
`./code/tests/cc-python-numeric.sh --link-only` for the live Linux checks
and offline guest link. Both the reader and the resulting ELF must be
free of undefined symbols.

On x86-64 with CPython 3.12.3, the float and complex object sizes are 24
and 32 bytes. Their payloads start at offset 16. Each run tests 4,096
object pairs and 28,672 calls. The checksum is `25ff12fa63ea933f`. Two
launches must match the host report exactly and return zero.
