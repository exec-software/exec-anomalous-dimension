<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0005 · Spend a scoped approval at dispatch

Accepted for the hosted preview on 2026-12-25.

## Context

A discovered action is useful to both a person and an assistant. Either can
request an action in a desk whose target has changed since discovery.
Fission's status query and lifecycle actions all take an empty argument
object. The identity of the selected guest therefore lives outside that
object. The same guest name can refer to a new session.

## Decision

Maintain one live host object per approved use. Bind its scope to the exact
subject, session, desk placement, target and generation, and bind its action
to the declaration bytes, module, verb, consequence and argument encoding.
Compare the package's combined capability requirements to an independent
rule. Refuse missing, extra or duplicate rights and unresolved port needs.
The trusted host controls human confirmation, current policy and scheduling.

Close before checking the presented use. This prevents a failed comparison
from leaving authority available for replay. Expiration is exclusive. A
business operation that fails after consumption still spends its approval.
Keep grants out of package data, preferences, snapshots and IPC.

## Host session lifetime

A long-lived desk holds a separate session per authenticated binding.
The provider replaces its opaque generation before reusing a guest slot.
The host chooses an unrelated unique public tag. One sequence identifies
the pending use. Replacing it discards the previous use, so a delayed
reply cannot spend a fresh decision. Revocation closes all aliases and
a provider generation mismatch retires the binding even if every subject
field still matches. The host can compare the last receipt against its
own record. That comparison authenticates neither the caller nor the
guest and grants no authority. A receipt discloses only the tag, sequence
and decision. A status result requires its own authorized channel.

## Separate kernel path

On Anomalous the supervised Ny demonstration now makes six launches. A
supervisor removes the send right between port declaration and the next call.
The kernel denies the attended request before copying the body. In a separate
launch the send right remains present and actor policy refuses the unattended
request. Only the latter reaches the actor ledger. A guest can neither approve
its own operation nor renew a withdrawn right. A hosted approval has no
authority over that channel.

## Verification

`make admission` exercises the host API in Ny and Matrix. `make fission`
uses the application's own declaration. The two live Fission checks
exercise a private TCG provider and guest replacement with simulated callers.
`make a2e` compares pure state
transitions and warrant decisions in an isolated A2E test. `make vessel`
checks the freestanding guest against the chosen OS revision. Each test
exercises a separate boundary.
