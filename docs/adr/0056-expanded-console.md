<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0056 · Link larger console programs with an explicit memory map

Accepted on 2026-12-29. Extends [the large layout](0038-large-console-layout.md)
and [writable initializers](0045-initialized-state.md).

## Problem

A 16-bit image histogram with 64-bit counters needs 512 KiB before
accounting for the calibration curve, cumulative counts or input buffer.
The previous large map allows 8 KiB of state and a single stack page.
Changing its addresses would break previously approved executables.

## Decision

Select `--expanded` only at final link. Assemble the corresponding Ny
entry point and compile the C allocation and input support for that map.
Check the binding marker and reject conflicting layout choices. Keep
the earlier offline bindings available for the layouts they implement.

[Anomalous ADR 0360](https://github.com/exec-software/exec-anomalous/blob/eb16dd407033509d17db5471acd778db2eb9043f/docs/adr/0360-expand-the-reviewed-console-map.md)
defines a 128 KiB executable segment, 640 KiB of writable state, a
256 KiB arena and a guarded 64 KiB stack. Use 32-bit allocation sizes
on this map so a 65,535-byte block cannot be mistaken for a free slot.
The two earlier maps retain their 16-bit tables.

Allow a complete expanded ELF of up to 256 KiB in a catalog that
advertises that capacity. The large and expanded layouts require this
loader, so check the final file size after moving debug information out
of the guest image and before publishing either output. Compact programs
can also be embedded. Enforce their transfer limit only for post-boot
delivery. Check the ELF state address and per-file limit
before sending any program. Verify the guest's layout and executable size
independently for each launch. The guest still authenticates the whole
ELF against the catalog. Keep snapshots at 64 KiB. Accept the newer
kernel's network probe only at its defined position and only if it
reports no device, as required by the launcher configuration.

A full batch can transfer 2.5 MiB over emulated COM1. Even the eight
histogram and counter launches exceeded the earlier 75-second deadline
under load. Compute one absolute deadline before starting QEMU from
local program and snapshot sizes, counting repeated deliveries separately.
Keep a 75-second minimum and allow 30 seconds plus one second per 8 KiB
rounded up, up to 350 seconds for a maximum batch. A slow guest cannot
request more time.

## Tradeoffs

The expanded allocation table consumes 64 KiB of state. Linker padding,
runtime tables and writable initializers also consume space. The loader
needs contiguous physical frames and a larger staging buffer. A small
program retains its original footprint unless the caller explicitly
opts in. These fixed limits still exclude many hosted applications.

## Verification

Run `make cc-expanded` against the [pinned checkout](../integrations.md#link-a-larger-program).
Compare a full image with hosted C and an independent Python calculation.
Check truncated input, repeated use after failure, all three layouts on one
disk, allocation growth and reuse, and the frame ledger after every exit.
Link errors must preserve the previous ELF and its debug companion.
Run `make cc-expanded-limits` to verify the last byte of each region.
Calculate the required padding from a probe link so runtime changes are
accounted for. Pad the finished ELF to the full transfer limit before
approval. Repeat with `./code/tests/cc-expanded-limits.sh --stress` for
eight full-size transfers and eight full snapshots in one boot.
Run `make cc-large cc-loader cc-input cc-console` for compatibility and
`make verify-package` for a fresh offline installation.
