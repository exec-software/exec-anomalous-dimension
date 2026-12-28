<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0024 · Run a reviewed console application

Accepted on 2026-12-28 for Linux development hosts and the Anomalous
x86-64 console test image. Extends [0022](0022-c-entry-and-console.md)
and [0023](0023-hag-info-vessel.md).

## Problem

The HAG Info test knows the program's four messages and its exit status.
A developer needs to run a different linked program without adding a
kernel branch or deciding its output in advance.

## Decision

Add `dimension vessel-run --sha256 HEX PROGRAM.elf` as an explicit step
after linking. The operator supplies the approved digest of the complete
ELF. The [Anomalous image builder](https://github.com/exec-software/exec-anomalous/tree/f59264c8a995e1e85b8f9b471a90b53d446206f1)
checks the digest, layout and symbols and compares the finished disk's
read-only header and executable bytes with the reviewed snapshot. It
reports the disk digest. The kit serializes builds sharing an OS checkout
and verifies a private disk copy before booting it.

Keep the existing Ny entry and the OS rite ABI. Use the kit's Bash dispatch
and a Python standard-library test harness for Cargo, QEMU, file locking
and serial JSON verification, following the HAG guest test. This adds no
interpreter or additional rights to the guest. The [verifier](../../code/kit/vessel_run.py)
accepts only ordered boot, task, write, exit, release and success records.
It checks body and reply counts, the signed status, permissions, wiping
and frame accounting. A write is one complete NUL-free UTF-8 message.
Hex encoding separates guest text from the supervisor's records.

### Offline replay

A reviewer with only a disk should be able to repeat the boot without a
compiler checkout. `vessel-replay` takes the independent digest of the
whole 16 MiB disk. It checks a bounded snapshot before QEMU starts, uses
the same machine configuration and verifies the same guest lifecycle.
The approved disk already includes the kernel. Its digest must come from
a trusted source. Replay checks the guest-reported executable size against
the ABI bound and does not infer an ELF identity from the disk.

## Tradeoffs

This is an opt-in development boot for a reviewed program. Each ELF
requires a new disk. The profile provides no input, file access, device
enumeration or application installation. The digest pins bytes without
establishing provenance. A trusted OS checkout and build tools are still
required. The fixed HAG proof remains useful because it rejects a changed
title even if the caller approves a new digest.

Buffering up to 15 writes of 511 bytes keeps the host from reporting
partial output on failure. Status 125 with a diagnostic signals a harness
error. The shell sees a successful guest's low eight status bits, including
125 if the guest chose that value. The OS transcript carries all 32 bits.

## Verification

Follow [the integration guide](../integrations.md#run-a-reviewed-console-elf).
`make cc-console` checks the transcript parser and boots C and C++ examples.
It replays a successful disk without the OS checkout and includes zero writes, the full write budget, an overrun and digest
refusals. Select the GNU header example with `ANOMALOUS_TEST_GXX=1`.
Set `HAG_ROOT` to compare all 172 bytes from the archived C program with
its hosted no-device reference. Run `make verify-package` to exercise the
distributed verifier offline.
