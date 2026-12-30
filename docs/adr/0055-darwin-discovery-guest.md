<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0055 · Verify Darwin dependency discovery with two external programs

Accepted for the single-threaded x86-64 guest on 2026-12-28.
Extends [ADR 0054](0054-darwin-startup-guest.md).

## Context

The startup executable names both libraries. A loader that loads exactly
the executable's direct dependencies could pass that test without
following the dependency from bindings to reply. An executable embedded
at a fixed address also leaves image placement untested.

## Decision

Keep the [original client](../../code/tests/darwin.c) and its pinned
[startup files](../../code/interop/darwin/startup-reach.nildata).
Build a [second C program](../../code/tests/darwin_discovery.c) against
the same header. It imports only `_write` and `__exit` from bindings.
The write wrapper still imports the Ny result function from reply,
which must initialize before bindings. The second client checks both
signed results and writes a distinct ten-byte message.

Use one OS disk containing the two libraries. Supply each executable
externally and boot it at 96 and 320 MiB. The kit checks both objects,
file digests, dependency names, symbol ownership, chained fixups and
the disk contents. It requires each image to move between runs and
replays each transcript with the supplied executable. The OS checks
the actual mapped addresses and initializer order under
[ADR 0278](https://github.com/exec-software/exec-anomalous/blob/b5c0a80a2838d7d393dea0a61dc2abb68ba0080c/docs/adr/0278-discover-darwin-images-at-boot.md).

## Alternatives and consequences

Reordering two direct loads would leave the dependency on reply visible
in the executable. Omitting the call to `__error` removes that direct
edge and also changes the consumer's stack frame. The
[discovery record](../../code/interop/darwin/discovery-reach.nildata)
therefore names only `write` and `_exit`. The second program makes no
claim about reading errno. The first client's earlier evidence stays
intact. Changes to either compiler output or runtime file require new
measurements. The test adds no native rites and covers no filesystem
search, general macOS application startup or concurrent execution.

## Verification

Follow the [Darwin guide](../../code/interop/darwin/readme.md#two-external-programs-on-one-disk).
Run `make kit`, `make darwin` and `make darwin-discovery-guest`. Check
all four boots, distinct outputs and nonzero slides. Swapping the
executable during replay must produce a digest mismatch. The startup
verifier must reject the additional discovery record. Replacing an
object, adding either program to the disk or duplicating a library
must fail the kit checks. Run `make verify-package` to compare two
archives and verify the extracted kit after both offline setups.
