<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0040 · Sort and search C records with bounded storage

Accepted on 2026-12-28. Extends [the vessel library](0026-vessel-standard-library.md).

## Problem

Code that uses `qsort` and `bsearch` needs a comparison callback over
records of arbitrary width. The stack is 4 KiB in both console layouts.
A recursive quicksort can exhaust that stack on bad partitions. Copying
a single record onto it can exceed the limit as well.

## Decision

Use iterative heapsort and swap records a byte at a time. Pass pointers
into the array to the comparison function. Use a half-open range for
binary search and pass the caller's key first. An empty range needs no
comparisons. Both algorithms use constant scratch space and no allocator.

Keep the C function available by name or address. In C23 a generic
macro preserves the qualification of the array without evaluating any
argument twice. Follow the [C library search rules](https://www.open-std.org/jtc1/sc22/wg14/www/docs/n3220.pdf#page=383)
and the [C++ transition to C23](https://www.open-std.org/jtc1/sc22/wg21/docs/papers/2025/p3348r4.pdf#page=11).
The default C++ headers provide the traditional `void *` return through
C++23 and separate mutable and const overloads in C++26 mode. All call
the same C symbol.

## Tradeoffs

Heapsort bounds the comparison count to O(n log n). Byte swaps can be
slow for wide records. Sorting is unstable and a binary search can find
any equal record. The [ranking example](../../code/examples/rank.c)
walks back over ties before reporting a position. Callers must supply
a consistent comparator. C++ objects must be trivially copyable.

## Verification

Run `make cc-sort` to compare the target object with libc for aligned
and unaligned records, both orders, duplicates and widths up to 8,193
bytes. The test checks callback addresses, intact boundaries and the
search comparison limit. It also links C17 with C++23 and C23 with
C++26. Set `ANOMALOUS_ROOT` to the large-layout checkout and run
`make cc-sort-guest` for a mixed C and C++ guest followed by the score
reader, including empty arrays, full capacity and malformed input.
