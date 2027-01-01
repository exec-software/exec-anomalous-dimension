<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0083 · Disclose one checked hardware observation at a time

Proposed for the hosted preview on 2027-01-01.

## Context

A user can ask how much Radeon memory is visible or whether a storage
diagnostic finished. Handing an application a boot transcript would
disclose unrelated devices, addresses and private system state. A boot
framebuffer does not identify its adapter. A programmed PCIe size can
exist without a measured resource. A SATA link or a successful stop
does not establish a successful disk read.

## Decision

Add [anomalous.hardware](../../code/anomalous.hardware/readme.md) and a
[headless declaration](../../code/examples/hardware.nildata). Keep the
producer, immutable capture, caller identity, clock and grant inside
the trusted host. A person and an assistant use the same path with
independent policy decisions. Each reading has its own permission.

Use [admission](0005-hosted-approval.md) to bind the declaration, caller,
placement, verb, target and generation. The host must check policy and
the [installed build](0009-application-inventory.md) again before use.
Spend the grant before parsing. Denial, expiry, a changed binding, an
incomplete report or an unsupported schema returns no hardware view.
Do not convert a decoder failure into an affirmative observation.

Return detached counters, flags and fixed status labels. Keep the PCI
selector, raw masks, table locations, command bytes and diagnostic lines
private. A PCIe reading covers one complete configuration group. A
capability present on an unmeasured display still requires the explicit
MSI-X refusal. A generic device cannot provide a Radeon reading.

Separate a measured observation from a qualified diagnostic. Only the
specific q35 recovery and disposable-sector checks can yield `qualified`.
An unconfirmed result yields `outcome_unknown` without a byte count.
No status implies access to a device, the presence of a service or the
authority to retry a command. The clock reading records the measured
counter frequency while PIT delivery remains in place.

## Tradeoffs

The strict schema intentionally rejects extensions until reviewed.
The host must correlate one complete capture to the current target.
A well-formed record does not authenticate its source. The API cannot
verify earlier disclosure, install a driver, set a display mode, change
a BAR, redirect interrupts or read a disk. Free-standing programs cannot
use these hosted NILData and policy dependencies.

## Evidence and verification

The [fixture](../../code/anomalous.hardware/tests/hardware.jsonl) holds
independent reports. Never present the fixture as a single machine.

- The boot display, AHCI discovery and recovery records came from the
  [isolated q35 proof](https://github.com/exec-software/exec-anomalous/commit/88e8188016193407aee6786df2e026059e750a4c).
  The VGA fallback is a synthetic control using the kernel's exact schema.
- The [Radeon collector](https://github.com/exec-software/exec-anomalous-vesper-radeon/commit/b64b5fdbd97b1b0fb8e8c287e9ddeadfe307bbbd)
  measured 64 GiB visible on a 64 GiB BAR0. Independent programming was
  unavailable. The test also exercises all 28 encodings using synthetic data.
- The [disposable disk](https://github.com/exec-software/exec-anomalous/commit/2792ae83eef24e3a9bd0337dbcffc0c46502fda2)
  produced a verified 512-byte read and a separate lost-completion result.
- The [PCIe boot](https://github.com/exec-software/exec-anomalous/commit/b8ed02bc1c6e2dad33eb6874a98b846943d310fb)
  supplied five MSI-X vectors, an unmeasured display and a rejected mapping
  in separate cases. The generic ReBAR input is synthetic.
- The [q35 clock test](https://github.com/exec-software/exec-anomalous/commit/d932dd13b061efea5d21c86d83f510b276790df7) measured 2,994,664,108 Hz
  in one boot. The fixture includes that result and a separate refusal
  without host permission. Both retain PIT delivery. Frequency bounds
  and malformed retirement fields have separate negative cases.

Run `DIMENSION_HARDWARE_NATIVE=1 make hardware`, `make check` and
`make verify-package`. The focused check uses staged Ny and Matrix clients,
then replaces a measured build under a pending grant and compares persisted
inventory bytes across the VM and native routes. The kit checks CLI reach
and rejects a freestanding object. The archive check repeats the tests
outside the checkout with offline setup.
