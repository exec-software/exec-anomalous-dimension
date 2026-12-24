<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.warrant

Opens onto the **permission system**. A warrant is authority to act: granted by
somebody, carrying a reason, revocable, and able to expire.

This dimension publishes the **names behind the numbers**. A program is refused
by the permission system far more often than it calls into it, so what a
developer needs here is not a way to ask — that is
[`anomalous.rite`](../anomalous.rite/readme.md) — but the vocabulary to say what
it is asking, and to read what came back.

## Why it exists

`anomalous.rite` already carries the permission surface a program touches:
`port_declare(endpoint, emits)` names what everything leaving a port is labelled
with, and `endpoint_receive(endpoint, purpose)` states what a value is wanted
for. Both take an `i64`.

A number is not a name. If the names behind those numbers live anywhere but one
published place, every program binds its own, and the rules drift apart while
every one of them still compiles — each reading correctly and meaning something
else.

**A program never writes a number here.** It says `consequence_outward`, not
`3`. The numbers are ours and they will move, for the same reason the rite
dimension refuses to publish operation numbers.

## The five links

Authority is checked at **every link of a transaction**, not once at its edge.
Five questions, each asked of different evidence, and **none implying another**.

| Link | The question |
| --- | --- |
| `expose` | May this module offer this at all? |
| `emit` | May this leave the module? |
| `connect` | May this flow from here to there? |
| `use` | Does the data itself permit this, wherever it has got to? |
| `act` | May this actor do it unattended? |

They are names and not numbers because a refusal has to be able to say which
question it answered. "Refused" tells a developer nothing. "Refused at
`connect`" tells them the person never allowed these two things to be joined.

The third is the one that makes composition safe to offer. Neither vendor knows
about the other, so neither can have agreed — the person did, and the host makes
that specific. A kit whose pieces anybody can connect is only shippable if the
connection itself is what gets authorized.

## The six consequences

What an operation costs **if it is wrong**. Not a trust level and not a
severity: a question about reversibility and reach.

| Consequence | Unattended? | Why |
| --- | --- | --- |
| `arrangement` | yes | Undoable, local, visible the instant it happens |
| `preference` | yes | Persists, but affects only this surface |
| `execute` | no | Runs code, with effects the surface never sees |
| `outward` | no | Seen by somebody else by the time it is regretted |
| `destructive` | no | Destroys what a person would recreate by hand |
| `interrupt` | no | Takes the person's place in their own work |

The sixth is the first that is not about damage. By the letter of the first five
an interruption is `arrangement` word for word — undoable, local, instantly
visible, running no code — so without its own word an unattended agent could
seize somebody's screen as freely as it can move a card. What the first five
measure is what a change costs to *put back*; this one costs nothing to put back
and takes something that cannot be returned.

`unattended_may` is published so **a program can predict its own refusal rather
than discover it**. A program that knows an unattended agent cannot execute can
offer to queue the work until somebody is present, which is a far better
experience than a refusal the user has to interpret.

If this ever disagrees with what enforces it, the enforcement is right and this
is a defect in the kit. That is the only direction the error can run: a program
cannot grant itself anything by believing this file.

## Reading a verdict

Every verdict carries a reason, **for a grant as much as for a refusal**. A
permission system nobody can read is one nobody supervises.

Show `because` to the person rather than inventing your own wording. That
sentence was written to be read by whoever is sitting there, and a program that
replaces it with "permission denied" has thrown away the only part of the answer
that helps.

`grantable` is the distinction most often got wrong. `false` means refused by
policy; `true` means refused by **absence**, and absence is a thing somebody can
fix. A program that treats the two alike either nags about a dead end or gives up
at a door.

## What this dimension does not do

It does not decide anything. It declares, names, and reads. The enforcement is
elsewhere and what the policy *says* is decided above it; a declaration cannot
soften a refusal and nothing here tries to.

## What not to rely on

Four, listed under `reach.open` in `dimension.nildata`. They say what **not to
build on**, which is what a developer needs. They deliberately do not say how any
of it fails: this repository is public, and that belongs in the private records
with the people who can fix it.

The one most likely to be built on wrongly:

**Attendance alone is not a security boundary.** Whether somebody is watching is
a fact the system is *told*. That makes it the right input for deciding what an
agent should do by default, and the wrong last line of defence for an operation
that matters. Use it to choose behaviour; do not make it the only thing between
an agent and something that cannot be undone.

The same in the other direction: **a value arriving with no label is not thereby
safe.** The fourth link permits every use of an unlabelled value because it has
nothing to judge — correct for the value, wrong as an assumption about the
system. If what you receive matters, require the label rather than inferring
permission from its absence.
