<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0058 · Check three Darwin writes before returning from main

Accepted for the single-threaded x86-64 guest on 2026-12-30.
Extends [ADR 0056](0056-darwin-main-guest.md).

## Context

The existing C program writes one greeting and returns. Its output
cannot tell us whether a second call after a successful reply would
reach the Ny service, read a different address or report the right
byte count. Checking only the final line would miss a lost or merged
call if the resulting bytes happened to match.

## Decision

Keep the original program and add [a second main](../../code/tests/darwin_writes.c)
with its own [reach record](../../code/interop/darwin/writes-reach.nildata).
Use the same constant array, C declaration, runtime entry and two
libraries. Write the greeting in three consecutive slices of 7, 6 and
2 bytes. Check every result in C and return one on the first mismatch.
The runtime receives zero only after the three full writes.

Verify each executable against its own digests. For both memory sizes,
replay the log against the linked client and check each request and reply
in order. Require the second and third buffers to start 7 and 13 bytes
after the first. Check the bytes, return values, zero errno, exit status
and resource restoration. The new program makes four traps and receives
three replies. The exit trap never resumes the client.

## Alternatives and consequences

Using multiple arrays would also require a rule for gaps and alignment
between constants. Slices of one array exercise changing pointers and
counts without changing the loader's data layout. Two examples with
identical stdout make the call boundaries observable in the tests.
This evidence covers one thread and three successful calls. It leaves
partial writes, other descriptors, buffered I/O and general memory
buffers open.

## Verification

Run `make darwin`, `make darwin-writes`, `make check` and
`make verify-package`. Follow the [guest guide](../../code/interop/darwin/readme.md#write-the-greeting-in-three-calls)
to run `make darwin-main-guest` and `make darwin-writes-guest` in
sequence. Check both 96 and 320 MiB transcripts. A changed slice,
an unexpected count or a repeated buffer must fail verification.
The earlier discovery client and the startup verifier must reject
the new logs.
