<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0084 · Report the shared arena reservation at application exit

Accepted on 2027-01-01. Extends [stack measurement](0075-stack-usage.md)
and [arena reuse](0079-arena-search.md).

## Problem

A guest can have plenty of stack space and still exhaust the shared
arena. For example, the [A2E matcher](0083-a2e-pattern.md) initially ran
out of space before it could report the instruction limit. Inspecting
only C allocation calls would miss direct Ny allocations. Sampling from
the host after Ny context teardown would always report zero.

## Decision

Accept `--arena-usage` on a final link. Select the existing application
exit wrapper even when no application code imports C exit functions.
Read `nyrt_heap_used()` immediately before returning from that wrapper.
This includes any handlers, destructors and output transfer due on the
chosen termination path. Write one six-digit decimal count directly to
the console without opening a stream or using the heap.

Leave the allocator and the NIL runtime unchanged. The report needs
neither a table of allocations nor a C allocator for Ny-only programs.
Allow the stack and arena options together. The arena report precedes
the stack report and its own stack writes can affect the latter.

## Tradeoffs

The count is the end cursor of the current Ny region. It includes
alignment and released C slots because they remain reserved for reuse.
It cannot distinguish fragmentation from live objects, measure other
regions or account for failed requests. An application that reinstalls
a region discards the preceding cursor. Fatal failures bypass this
wrapper, including `abort()`. The diagnostic costs one console record.
A short write returns 125. Exceeding the kernel record budget can
instead stop the launch before any transcript or file is published.

## Verification

Run `make cc-arena-usage` with the expanded loader. Verify exact cursors
on all three layouts, an uninstrumented control, Ny-only allocation,
the full and empty arena, exit paths and exhaustion of console records.
Run `make cc-a2e-pattern` with the pinned sources to verify that binary
stdout still matches Linux and both stack fills give the same arena
reading on the largest successful reply and both expensive limit cases.
