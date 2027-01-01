<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0079 · Skip occupied slots when allocating C storage

Accepted on 2026-12-31. Extends [arena reuse](0021-vessel-storage-reuse.md)
to workloads with many live objects on the [expanded layout](0056-expanded-console.md).

## Problem

A first-fit search starting at slot zero on each call visits 134,225,920
slots while filling a fresh 256 KiB arena with 16,384 one-byte requests.
Every request consumes one 16-byte slot. Reusing Ny's allocation cursor
as the search start would strand freed blocks and alignment padding.

## Decision

Keep the earliest possible free slot alongside the arena limit. Both
indices fit in the eight bytes previously used by the limit. No slot
before this index is available to C. The search advances the index over
occupied slots, including those owned by Ny. A successful claim that
starts at the index advances it to the end of the claim. A free or a
shrinking resize lowers it to include the released range. Installing a
heap or ending a context resets it.

An alignment mismatch or a short free run leaves the index in place.
A later request might fit there. Allocation order and the shared Ny
cursor keep their existing first-fit and high-water semantics.

## Tradeoffs

Filling an empty arena with single-slot requests now visits each slot
once. Fragmented reservations can still require a full scan. The index
assumes the same single-threaded lifetime as the slot table. Additional
checks cost some code space. No additional arena bytes are reserved.

## Verification

Run `make cc` for mixed allocation traces, resets and C++ reuse. With an
expanded console checkout in `ANOMALOUS_ROOT`, run `make cc-arena`.
The same C object links three times. Each boot fills the arena, shrinks
the allocation to one byte and refills every remaining slot. The next
task reclaims a 224-byte gap between an odd Ny allocation and a 256-byte
aligned C block. The last task forces a failed resize and then moves
a block between two live Ny allocations. On expanded it verifies all
65,537 source bytes after the move. Every task must enter with a zero
cursor and finish at the expected limit.

For an independent work count, increment a counter once at the top of
the search loop in `reserve`. Start with a fresh context and count only
successful one-byte requests through the last slot. Compact, large and
expanded require 256, 1,024 and 16,384 visits respectively. Exclude the
request that tests exhaustion. These counts describe search work. Guest
execution time depends on the program and machine.
