<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# pages — the standards this project carries

Every Execute project carries the company standard that produced it, so a
clone is never missing the rules it is held to. These pages are that standard.
They are not project documentation: a project's own docs live in its tree.

## Corporate

- [`corporate/identity.md`](corporate/identity.md) — who Execute Software is,
  and the wording that every about or credits surface uses verbatim.
- [`corporate/roster.md`](corporate/roster.md) — the canonical people and the
  roles they are credited under. A project's `contributors.md` renders from
  this; do not fix a credit in one project alone.

## Licensing

- [`licensing/licensing.md`](licensing/licensing.md) — the default licence, the
  exact notice line, per-unit licensing, and third-party attribution.

## Development

- [`development/decisions.md`](development/decisions.md) — architecture
  decision records: when one is required, how they are numbered, and why an
  accepted record is never quietly reinterpreted.
- [`development/experiments.md`](development/experiments.md) — pre-registration,
  tripwires, verifying the artifact rather than the source, and reporting a
  null honestly.
- [`development/versioning.md`](development/versioning.md) — the rolling
  scheme: one whole number per unit, advancing per qualified release, pinned
  exactly by a parent.

## Operations

- [`operations/repositories.md`](operations/repositories.md) — the
  `exec-<product>-<category>-<name>` scheme, submodule assembly, visibility,
  and why every unit stands alone.

## Format

These are Markdown today. They are meant to become **NILMarkup**: our own
format, shipped with the NIL STL, with the graphics and recorded code output
Markdown lacks. It is specified in
[NIL-0037](https://github.com/exec-software/exec-nil-framework/blob/master/docs/design/NIL-0037-nilmarkup.md),
which is Proposed — no parser exists yet.

[`../pages.nilmarkup`](../pages.nilmarkup) is this index written in that
notation. Nothing renders it today; it exists to exercise the format, and it
already found one gap in the spec. This Markdown copy is what actually renders
until a parser ships.
