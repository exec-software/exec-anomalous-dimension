<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0006 · Scope a preference to one declared property and live session

Accepted for the hosted preview on 2026-12-26.

## Context

The Editor card declares a theme. An assistant can need that one value
without needing every other preference in the editor's context. The
Oculus profile uses a similar single key, `layout`, to point to a larger
object. Its host needs to check the settings snapshot before updating a
companion file. Copying internal storage rules into every consumer couples
them to the snapshot format.

## Decision

`plan_property` retains the module plan, property name, description and
type. Anyone can discover these public fields through Reactor. Stored
values never enter a package, the public plan or its search results.

The standalone settings dimension has a single-property entry point and a
freshness check. A blank property is invalid there. A host that deliberately
needs the wider scope can still call `bind_settings`. A check of an
unrelated key reveals no value, label, version or indication of existence.
The format on disk stays ADKS1. Before returning a durable value and before
publishing an update, the store checks the current snapshot against the
digest it last accepted. Unexpected storage changes retire the whole
store. A preflight cannot reserve a future write or make two files atomic.

The optional properties dimension joins a declared property, a trusted rule
and a live admission session. Only the host can decide which callers may
share a context. The persistent key omits the transient instance ID.
Each operation still checks the exact instance, actor, subject, provider
generation, declaration and lifetime. Bindings use a temporary settings
slot for one operation, so a disconnected client leaves no live storage
slot waiting for collection. Revoking a session invalidates both property
access and pending action requests. Normal preference reads and writes
leave the one-use approval untouched.

## Verification and limits

`make properties` runs a strict VM client and a Linux process test.
`make applications` checks store isolation, recovery and Reactor search.
Property tests cover a changed declared type over a retained value,
conflicting writes, parent and sibling revocation, expiry and rollback of
the observed tick. The Linux test maps a sender process to a test role,
observes a disconnect before dispatch and starts a fresh host over the
same profile. It does not qualify arbitrary concurrent disconnect races,
human login, persistent policy, durable audit or OS-native admission.
The native service and production gates remain in
[ADR 0002](0002-application-packages.md).
