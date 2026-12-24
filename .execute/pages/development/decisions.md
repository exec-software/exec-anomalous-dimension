<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Decisions

Long-lived interfaces need durable reasoning rather than oral history. A
material architectural decision is a record in the project's `docs/adr/`, with
context, decision, consequences, and alternatives.

Status is one of **Proposed**, **Accepted**, **Superseded**, or **Rejected**.
An accepted record is immutable except for corrections: a changed decision gets
a *new* record that supersedes the old one, and both link to each other. Never
quietly reinterpret an accepted record, and never reuse its number.

## When a record is required

- A new platform abstraction.
- A privilege boundary.
- A stable wire or artifact format.
- A compatibility promise.
- The reversal of a documented principle.
- **New platform-level vocabulary.** A word that enters the code needs a
  record; decorative branding does not belong in code at all.

## Numbering

Records are numbered in one sequence per project and never renumbered. Where a
project spans several surfaces, prefix by surface rather than splitting the
sequence — the NIL framework uses `NIL-` for shared infrastructure, `NY-` for
Ny-only behaviour, and `MAT-` for Matrix-only behaviour.

## Proving a decision

Many decisions here are not settled by argument but by evidence, and their
records say so in the title: *prove bounded interrupt time*, *prove bounded
vessel supervision*. Such a record states its gates up front, and stays
Proposed until the gates are met by something that was actually run.

A record describing behaviour must distinguish what was measured from what is
believed. Compiling is not working. A declaration in the source is not a
feature in the build. Where a gate is unmet, say which, rather than widening
the claim to cover it.

## Nothing is fully retired

A falsified approach is recorded as *this implementation, at this scale,
failed this way* — never as impossible. Keep the record, keep the reasoning,
and frame a null result as how it failed. Ideas come back when the scale, the
substrate, or the surrounding system changes.
