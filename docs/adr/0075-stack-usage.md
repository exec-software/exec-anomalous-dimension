<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0075 · Observe stack writes across the Ny call

Accepted on 2026-12-31. Extends [HAG memory observations](0064-hag-memory.md),
[static lifetimes](0063-cxx-lifetimes.md) and [checked errors](0074-checked-errors.md).

## Problem

The HAG word counter measures writes in its own application body. It misses
global constructors and destruction, assumes a single stack page and requires
changes in the caller. A port can reach its deepest frame during initialization,
unwinding or shutdown. Its input can also move the stack mapping.

## Decision

Add `--stack-usage 0xa5` and `--stack-usage 0x5a` at link time. The linker
renames the generated Ny entry in its own temporary object and inserts a
small assembly wrapper. The verified OS entry and the initialized-data
adapter still run first. Links without this option use the original path.

The binding calls from the top of a page-aligned stack. Check that alignment
before writing. Use the binding's stack size of 4,096 bytes on compact and
large layouts and 65,536 bytes on expanded. Preserve the return address and
a saved register, fill the unused bytes below them and invoke the original
Ny function. Scan upward from the mapped bottom immediately after it returns.
Measure from the original top to the lowest byte that differs from the fill.
Only after sampling, format a fixed-size decimal report and send it in one
console call. Preserve the application status. A misaligned entry or a failed
report returns 125.

Repeat the same input with both fill patterns. Retain the greater observed
depth. The inventory comparison additionally requires both original output
reports to match the Linux reference.

## Tradeoffs

This is a lower bound for each instrumented execution. Frame space the task
never writes, restored bytes or data equal to the pattern can escape
detection. The wrapper adds 16 bytes to normal call depth. Its report
consumes one console operation. A fatal Ny failure never returns to the
wrapper and produces no measurement. The scan includes Ny context setup,
C and C++ initialization, application code and ordered teardown. It excludes
the binding's initial heap installation, the optional data copy and reporting.
Keep ordinary builds for admission and use this tool on test inputs.

## Verification

Run `make cc-stack-usage` on an expanded console. Check known 1.5 KiB writes
on both smaller layouts and 12, 20 and 44 KiB writes from a constructor,
main and a destructor on expanded. A matching byte pattern can conceal
32 KiB of writes. The complementary pattern must reveal them. Check that
aborting skips the report, a subsequent task starts fresh, and malformed
flags preserve the previous ELF and debug companion.

With GNU headers, the exception-enabled driver and the expanded floating-point
loader, run `make cc-checked-usage` to compare both instrumented builds of
the inventory port with Linux.
