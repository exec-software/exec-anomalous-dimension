<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0091 · Measure live and peak allocation payload

Accepted on 2027-01-01. Extends [arena reporting](0084-arena-usage.md),
[slot reuse](0079-arena-search.md) and [zpipe](0088-zpipe.md).

## Problem

The shared Ny arena cursor stays high when a C or C++ application
releases all of its objects. It also includes padding and allocations
made by Ny. That single number cannot tell a port author what the
application held at once or how much survived normal shutdown.

## Decision

Add an opt-in `--heap-usage` final link option. Compile the accounting
only for the instrumented allocator. Keep two 32-bit counters beside
the existing size table. The largest arena holds 262,144 bytes. Every
successful claim adds the requested size, normalized to one byte for
a zero-size request. A release subtracts the recorded size. An in-place
resize replaces the old count only after the space is available. Moving
a block counts both buffers until the copy finishes. A failed request
leaves the counters alone. Reset both counters when the region is
installed or the Ny context ends.

Read the counters in the exit wrapper. Emit one console record after
the selected shutdown callbacks and file writeback and before optional
arena and stack reports. A short write returns 125. Programs that never
select the C allocator report zero without pulling in the slot table
or lifecycle hooks. No Ny ABI or OS change is required.

## Tradeoffs

This measures payload served by Dimension, including its supplied C++
allocation operators. Direct Ny calls, allocator padding and replacement
allocators that bypass this implementation are outside the count. Live
bytes can represent intentional retention. The counters alone cannot
identify the allocation site or prove a leak. Measurement adds code,
eight bytes of counters, work on allocation paths and one console write.
Immediate and quick exits have different cleanup rules. Fatal failures
such as abort can bypass reporting. Compile without the option to keep
the original allocator and console budget.

## Verification

Run `make cc-heap-model` to compare both counters to a table of requests
and returned addresses after 16,384 operations on each memory layout.
The Linux test links the actual freestanding allocation code and NIL
archive. It reinstalls the same region and retires contexts with live
objects. Run `make cc-heap-usage` with the expanded loader to check
C and C++ lifetime and resizing behavior, literal report order, failed
links and uninstrumented controls.

Run `make cc-zpipe` with the pinned sources. All five paths must leave
zero C payload live, including the output limit and malformed input
errors. The decompressor must peak at 39,928 requested bytes with a
39,936-byte reservation. Compare this with the 202,576-byte compression
peak and reservation.
