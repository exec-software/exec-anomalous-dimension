<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0027 · Select reviewed console applications after boot

Accepted on 2026-12-28 for Linux hosts and the Anomalous x86-64
development image. Extends [0024](0024-console-vessel.md).

## Problem

The single-program proof couples a boot disk to one executable. Repeating
a task or switching between C and C++ programs should exercise cleanup
under a running kernel. Rebooting between programs hides that boundary.

## Decision

Use the [OS catalog and COM1 protocol](https://github.com/exec-software/exec-anomalous/blob/c9654326ae450577ea1ed75cb3e473c71ad7daf0/specs/system/kernel.md#post-boot-console-programs).
Keep ELF admission and disk inspection in the OS builder. The kit passes
one to eight reviewed file and digest pairs to that builder under the
existing build lock. It checks the disk receipt before publishing a copy.
The disk contains approved identities and mapping metadata. The host keeps
the complete executables.

Launch a private copy of the approved disk in QEMU. Use a socket pair
for serial traffic, with no TCP listener, guest network or monitor. Send
the count after boot and one complete file per indexed request. A task
may exit with a nonzero code. Before sending the next file, verify the
digest, length, source release, actual RX size, entry permissions, writes,
exit and return to the original frame count. Share boot and task checks
with the single-program verifier. Keep text and the optional serial log
private through the final record, EOF and emulator exit.

## Tradeoffs

The same disk can run different orders, silent tasks and repeated files.
A new identity requires a new catalog. A reviewed disk is a prerequisite
because the kernel enforces admission and produces the evidence. The
transport has a 64 KiB file limit and one 75-second deadline for the
whole session. Serial delivery adds no application input or storage rights.
Only the low byte of the first nonzero exit reaches the shell. A saved
transcript preserves all signed values. A failed session returns 125
with a diagnostic and no guest output.

## Verification

Follow [the integration guide](../integrations.md#launch-programs-after-boot).
Run `make cc-loader` with the assembled OS and optionally `HAG_ROOT`.
Check the disk for the approved hashes and the absence of their RX bytes.
Launch eight tasks, including an exact 64 KiB file, and compare bytes,
signed statuses and memory release. Change a byte outside the executable
segment of the second file and check that the first task's text stays
private. Run `make cc-console` and `make verify-package` for the original
profile and offline distribution.
