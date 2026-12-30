<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0048 · Compare CPython's generated built-in table with Linux

Accepted on 2026-12-29. Extends [initialized state](0045-initialized-state.md).

## Problem

A CPython port needs initialized name and function pointers. Building
a complete interpreter also requires platform headers and services
outside the current profile. We need a test that isolates the table
layout, relocation and callback issues using actual CPython source.

## Decision

Compile the same unmodified generated `config.c` twice. The hosted build
uses the full CPython development headers. The guest uses the same
unmodified import declarations, forward types and visibility macros,
with a test-only prelude for static declarations. Copy the four
required import headers into a temporary directory so the guest cannot pick up
the Linux configuration. Keep the prelude outside SDK include paths.
Verify table size and callback imports against the host object. Use stand-ins
that record their own identity. Compare the hosted names with the
interpreter's built-ins before using the hosted output as the reference.

On both systems report record size, alignment, offsets and every ordered
name and callback. Check null entries and the terminating sentinel. Change
the first name and callback and invoke the replacement. Run the guest
twice to verify that the second launch starts with the original table.

## Tradeoffs

The installed development source and built-in modules vary by CPython
build. Keep the test optional and require matching local files. The
table fixture exercises no interpreter or module body. A separate
[object test](0049-cpython-objects.md) checks layout and reference
operations with 3.12 headers. No CPython sources are redistributed.

## Verification

Run `make cc-python-table` using the
[documented prerequisites](../integrations.md#check-the-cpython-built-in-table).
Use `./code/tests/cc-python-table.sh --link-only` for the hosted reference
and cross-link without a boot. Only the guest run checks the target
layout and callback results against the reference.
