<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0052 · Verify the Darwin C consumer inside Anomalous

Accepted for the single-threaded x86-64 guest on 2026-12-28.
Supersedes the C reach status in [ADR 0051](0051-darwin-c-interop.md).

## Context

[ADR 0051](0051-darwin-c-interop.md) published three Darwin C declarations.
The assembly client demonstrated the runtime, and an object inspection
confirmed that Clang requested the expected names. Neither check could show
that a C program using the kit saw the correct signed return values and
errno through the guest boundary required by [ADR 0001](0001-verify-dimension-reach.md).

## Decision

Compile the kit's [C11 consumer](../../code/tests/darwin.c) for
`x86_64-apple-macos11` with Clang 18. The target supplies the external
name prefix. The client includes only the [kit header](../../code/interop/darwin/open.h)
and keeps each signed result in a volatile `long` so the next trap exposes
that value in the guest frame. An ordinary return from the consumer means
failure. Success requires `_exit(0)` to retire it.

Keep three different checks. The default kit test validates the scoped
reach record and the exact C inputs without requiring LLVM or a guest.
`make darwin` checks the freestanding object, including its single entry
and all three imports. `make darwin-guest` compiles the local consumer,
asks Anomalous to build and boot its Darwin C image, replays both logs
through the OS verifier and compares its linked input with the kit object
byte for byte. SHA-256 pins bind the header, source, object and Mach-O
executable to that evidence. The [pinned kit revision](https://github.com/exec-software/exec-anomalous-dimension/tree/fa3b8a3516798589b028517a5456bce19b7d67cb)
provides the same two source files for the [OS build](https://github.com/exec-software/exec-anomalous/blob/1e4631916b5881b87289334af9d03263155ea003/docs/optional-runtime.md#darwin-c-consumer).
LLVM 18.1.3 produces the reviewed object. The [Darwin runtime](https://github.com/exec-software/exec-anomalous-grimoire-darwin/tree/2d4863490fe1eeb621b160d92345fd521767e207)
supplies the archive and entry stub. [Anomalous ADR 0275](https://github.com/exec-software/exec-anomalous/blob/1e4631916b5881b87289334af9d03263155ea003/docs/adr/0275-run-the-darwin-dimension-c-consumer.md)
describes the 1,025-byte static image and entry address `0x1000002b0`.

## Alternatives and consequences

Reusing a passing assembly transcript would leave the compiler's calling
convention untested. A second transcript parser in the kit could drift
from the kernel's contract. Delegate boot and replay to Anomalous, and
keep the comparison against the public interface here. The guest test
requires a trusted, prepared OS checkout and the matching LLVM and NIL
tools. A change to a source or generated artifact requires a new review
and guest run before updating the evidence.

This proof applies only to the three declarations in the fixed C consumer.
It adds no callbacks, native rites or kernel permissions. The system still
has a single errno cell and this test exercises one thread. No dynamic
loading, general descriptor handling or arbitrary program admission follows.

## Verification

Use the [guest instructions](../../code/interop/darwin/readme.md#boot-the-c-consumer)
with a prepared Anomalous checkout. At 96 and 320 MiB require the same
pointer and errno values 0, 9, 9, a signed -1 with no accepted bytes,
then a ten-byte write with result 10, a terminal zero exit and restored
resources. Both transcripts must identify the caller as `c11`. The
raw and assembly runtime transcripts must fail C replay.
