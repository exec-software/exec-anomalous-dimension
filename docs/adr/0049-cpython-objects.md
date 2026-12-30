<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0049 · Exercise CPython's inline reference operations from C

Accepted on 2026-12-29. Extends [the built-in table test](0048-cpython-table.md).

## Problem

The import table only passes opaque object pointers. It cannot detect a
different reference count width, a misplaced type pointer or an incorrect
final release. The current guest lacks the interpreter's object runtime.

## Decision

When the selected development installation is CPython 3.12, compile a
second program. Use its unmodified `object.h` and `pystats.h` with
`Py_LIMITED_API=0x030B0000`. This selects the inline operations available
to 3.11 clients of that header. The 3.12 API level calls interpreter
functions that the kit cannot supply. The guest's test-only prelude
provides the little-endian target sizes, casts and declaration macros.
The hosted reference uses the complete matching `Python.h`.

Compare sizes, alignment and field offsets for fixed and variable headers.
Run 64 cycles with zeroed storage and a reference count of one. Exercise
`Py_NewRef`, `Py_XINCREF`, `Py_XDECREF` and `Py_CLEAR`. A test
`_Py_Dealloc` checks that the owner was cleared before the last release,
checks the count is zero, and frees the storage. Both launches must start
with an empty release counter.

## Tradeoffs

These are raw header records with no type object. The test checks the
compiler, memory allocator and CPython inline code. It cannot qualify the
stable ABI, type dispatch, finalizers, garbage collection or an interpreter.
Other CPython versions still get the table check when their generated
source and headers are compatible. Review their object headers separately.

## Verification

Run `PYTHON_FOR_BUILD=python3.12 make cc-python-table` with the
[development files and guest prerequisites](../integrations.md#check-the-cpython-built-in-table).
Both programs run twice. On the tested x86-64 build, the fixed header
occupies 16 bytes at 8-byte alignment. The count and type pointer sit at
offsets 0 and 8. The variable header occupies 24 bytes with its size field
at offset 16. Each run must report 64 final releases and return zero.
