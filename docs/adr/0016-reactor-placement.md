<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0016 · Resolve a Reactor command against the current desk

Accepted for the hosted preview on 2026-12-27.

## Context

An application supplies several units of functionality. A personal desk
can combine them with cards from other packages. A user may switch desks,
lose access to a card or replace an installation while a person or an
assistant is choosing a command. A menu index, title or package version
alone cannot identify the intended change.

## Decision

Keep a bounded [catalogue](../../code/anomalous.reactor/readme.md) in
the host, scoped to the requester's allowed installations. Register
each complete declaration against an independently supplied ID, version
and installation generation. Reject conflicting names before publishing
the change. Use stable IDs for the four kinds of placement. Preserve
the package's order for each view. Filter and display detached rows.

Resolve a choice once against fresh host state. Treat a return to the
same desk after a switch as a new context. Check the selected identity,
cell, revisions and live capacity. Retire old menus whenever the
inventory changes. The host serializes validation and publication.

For Lambda, build a candidate page and names table privately. A failure
on the last atom discards the entire edit. The host publishes one
replacement and owns undo. A new profile is a separate desk operation.
No placement creates a wire, launches code or authorizes a verb.

## Verification and limits

`make reactor` exercises the staged API and CLI. `make fission-placement`
uses the two Fission cards on Studio's existing layout and checks a late
collision. `make oculus-reactor` compares Monitor and Signal commands
with the in-memory Oculus controller and checks undo and redo. These
are separate integration tests. The running desktop has its own menu.

`make uniscreen` compares the SDK's command search and remapping with
a freestanding guest. The native menu can place built-in instruments.
That test leaves the hosted catalogue and the guest image independent.

An installer and a durable system inventory, authenticated caller and
executable identities, session withdrawal, and OS launch still belong
to the platform. The host supplies visibility, provider availability
and repeatability rules. See [ADR 0002](0002-application-packages.md)
for the remaining guest ABI requirements.
