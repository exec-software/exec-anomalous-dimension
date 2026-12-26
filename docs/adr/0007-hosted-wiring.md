<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0007 · Authorize data between two live card instances

Accepted for the hosted preview on 2026-12-26.

## Context

Reactor can place a card whose only function is to consume another
card's output. Monitor's CPU and Memory cards both export `usage` with
the same type. A saved Signal layout can remember an input while the
person has withdrawn permission to read Monitor. A port plan or saved
topology alone cannot identify a currently authorized transfer.

## Decision

Add a host-owned directional bond to [the kit](../../code/anomalous.wiring/readme.md).
The host chooses and authorizes a rule for a pair of authenticated
placements. Creation requires a person present, in line with Lambda's
connection control. Verify both declarations and exact capability sets
against that rule. A desk snapshot conveys placement and connection state.
Only host-controlled state can authorize the person, classification and
purpose. Keep application verb admission separate, including its refusal
of operations requiring a live port.

The bond copies the approved scalar fields and holds two revocable
session references. Recheck live state before both emission and use.
A single pending value provides bounded backpressure. A failed use for
the wrong purpose preserves the value. Withdrawal before use closes the
bond and discards the pending value, even if an earlier send succeeded.
A host must observe disconnects between calls and proactively retire the
bond. No caller can retract data already delivered.

## Verification and limits

`make wiring` exercises Studio including attendance, aliasing, a full
slot, purpose retry, clock rollback, expiry and stale state.
`make consumers` checks both real Monitor outputs and Signal's input.
The optional `make oculus-wiring` compares a synthetic sample against the
real Lambda and Oculus logic. At Oculus `c0e6304`, withdrawing Monitor
access parks the edge with its link revision unchanged. Deleting it
increments that revision. The test requires refusal and no payload for
both cases. A2E checks the desk metadata separately.

These checks run on development hosts. They do not install an OS provider
or connect this mailbox to kernel IPC. Direct sources avoid a claim about
preserving classification through forwarding. The host must enforce
single-writer routing, live authentication, executable identity, grant
changes and audit. See [the kernel proof](0003-vessel-links.md) for the
separate fixed-vessel path and [the release gates](0002-application-packages.md).
