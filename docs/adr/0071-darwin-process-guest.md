<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0071 · Check arguments and environment entries in one Darwin executable

Accepted for the single-threaded x86-64 guest on 2026-12-31.
Extends [ADR 0059](0059-darwin-writes-guest.md).

## Context

The first two returning clients declare `main(void)`. A loader could
supply empty vectors or reuse values from a previous launch and those
clients would print the same greeting. A second executable for another
argument list would leave open whether the program actually reads
the launch data.

## Decision

Link [one C11 client](../../code/tests/darwin_process.c) with the existing
entry code. Supply a [full](../../code/tests/darwin_process.txt) and a
[short](../../code/tests/darwin_process_short.txt) launch file separately.
The program checks the count, each string and both vector terminators
before its first write. The full input exercises a space, an empty
argument, an ordered environment and an empty value. The short input
exercises a different program name and an empty environment.

Reuse the existing greeting and compare arguments against slices of
that single constant. A full launch sends three writes and a short
launch sends one. Require the expected write boundaries, replies and
status for each input. The [reach record](../../code/interop/darwin/process-reach.nildata)
pins both files alongside the executable and providers. Each replay
checks the original input and image against the recorded digests.

## Tradeoffs

The same output makes a terminal transcript alone insufficient evidence.
The guest records expose the selected path while keeping argument and
environment strings out of those records. Comparing constant slices
keeps the example within the current loader's data layout. Passing a
vector to `main` leaves `getenv`, `environ`, writing directly from the
stack and general program startup outside this example.

## Verification

Run `make darwin`, `make darwin-process`, `make check` and
`make verify-package`. Follow the [guest guide](../../code/interop/darwin/readme.md#read-arguments-and-environment-entries)
to run `make darwin-process-guest`. At both memory sizes, require
7, 6 and 2 bytes for the full launch and 15 for the short launch.
Both must return zero with all resources restored. Replay must reject
a different executable, swapped launch files, an altered environment
value with the same length and verification without the input file.
