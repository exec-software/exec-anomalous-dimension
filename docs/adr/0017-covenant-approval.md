<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0017 · Bind a Covenant change to one reviewed plan

Accepted for the hosted kit on 2026-12-28.

## Context

A person or agent may check which package components can change. The answer
may differ across environments or after another operator updates one
component. A rollback can select executable code and must respect current
policy even when that code ran successfully in the past.

## Decision

Use [Covenant](../../code/anomalous.covenant/readme.md) for the existing
Anomalous package transaction concept. Expose three independently pinned
contracts through [hosted admission](0005-hosted-approval.md). A check
reads local metadata without fetching or executing a package. Update and
rollback bind the exact verb and lowercase SHA-256 of the complete reviewed
plan. Classify both as execution and require a person present at use.

Bind each operation to the provider declaration, person or agent identity,
login, placement, environment ID and current positive generation. Require
an independent host decision. Keep grants private to a serialized owner
and revoke on cancellation, disconnect or policy change. Every attempt
consumes the grant, including a mismatch, expiry or absent attendance.

The provider must compare the live plan and generation under its
transaction lock and retain that lock through any approved switch. It
verifies objects, current policy, health and platform rights. Restoring
previous bytes advances the generation. A rollback never restores a
session or reduces an [inventory](0009-application-inventory.md) object's
version. First-time provisioning needs a separate operator decision.

## Tradeoffs

A changed plan requires another review. A provider that cannot hold the
transaction boundary through activation must refuse the change. The kit
does not parse component graphs, inspect archives, issue kernel rights,
persist approvals or promise recovery after a failed switch. This
separation lets a host replace its package store without changing the
approval contract.

## Verification

Run `make covenant` for staged Ny and Matrix consumers. With an LLVM SDK
that supports native record arrays, run `DIMENSION_COVENANT_NATIVE=1 make covenant`
to compare native and strict VM results. Repeat with `COVENANT_ROOT` set
to the provider checkout. The tests read only its application declaration.
They distinguish check, update and rollback and exercise changed plans,
environment generations, caller identity, revoked grants, expiry,
attendance, declaration drift and replay.
