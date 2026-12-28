<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0023 · Run HAG Info as an Anomalous user task

Accepted on 2026-12-28 for the x86-64 development profile. Uses
[ADR 0022](0022-c-entry-and-console.md) and the OS vessel test harness.

## Problem

A successful link cannot show whether the operating system can enter
an existing C program, handle its output and release the task. The
normal Ny test has a fixed set of operations and expects different
text. Its successful result describes the Ny program.

## Decision

Compile the archived Execute HAG Info command from commit `93c464c6`
without editing its C entry or headers. Supply a target implementation
of the HAG platform query that returns zero Linux DRM nodes. The test
grants no device enumeration access. It tests the program's real
no-device path, including the original advice about Linux drivers.

Use the normal Dimension link and check the complete ELF for unresolved
imports. Separately, compare the program's output on a Linux test entry
with the original hosted application using the same platform query.

For the guest, export OS commit `21f7364c` and apply a
[test-only patch](../../code/tests/hag/vessel.patch) to the exported
kernel fixture and its existing image builder. The kernel fixture needs
a separate mode because a user program cannot select its own grants or
declare its output acceptable. The Rust additions are confined to those
existing test components. Production startup and the source checkout
stay unchanged. The standard Ny test still runs separately.

The image builder verifies its pinned runtime and builds the stock Ny
fixture. Its Ny import and interpreter checks apply to that fixture.
For the C run it selects the separately linked HAG executable by digest
before inspecting the ELF, checking the address map and packaging the
payload. The [verifier](../../code/tests/hag/verify.py) compares every
packaged executable byte with the ELF segment and checks execution of
the entry, C main, platform query, formatter and console rite under QEMU.

The kernel grants only console write and task exit. It requires four
exact UTF-8 messages, including their original line endings, followed
by exit 0. The run must leave the arena untouched, retire the channel,
wipe private storage and restore the initial frame accounting.

## Tradeoffs

The patch is specific to one OS revision. An OS update needs a review
of the fixture and the expected observations. The fixed program and
output contract do not provide general package admission, GPU access,
a Linux device namespace or a general-purpose terminal. Neither the
HAG archive nor its legacy Linux backend needs to change.

## Verification

Follow the [integration guide](../integrations.md#boot-the-c-program-under-qemu).
`make cc-hag-vessel` first changes one printable byte of the title in a
private copy. This image must fail on its first console body. The original
image must then reach `kernel.hag_info.passed`. With Clang 18.1.3 the
program used 6,622 of 8,192 executable bytes. The four messages were
35, 39, 27 and 71 bytes, totaling 172. The application exited 0.
