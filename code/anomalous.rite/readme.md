<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.rite

Opens onto the **kernel**. A rite is a discoverable, versioned operation
schema: the thing a program asks the kernel to perform, named rather than
numbered, with a declared shape for what it carries.

This is the narrowest and most load-bearing dimension in the kit. Everything
else a program does on Anomalous is reached through something that was reached
through this.

## What a program may ask for

Eleven operations. Each one requires its own right, and a program holds the
rights it was granted and no others — there is no operation that a program can
reach by holding a different one.

| Rite | Right (bit) | What it does |
| --- | --- | --- |
| `console_write` | 0 | Write bounded text or structured events to the visible console |
| `input_read` | 1 | Consume bounded physical-input events |
| `task_exit` | 2 | Terminate the calling task with an explicit status |
| `task_yield` | 3 | Yield without transferring ownership or authority |
| `display_update` | 4 | Submit bounded display updates to a surface |
| `session_input_read` | 5 | Consume semantic actions from one authorized session route |
| `semantic_surface_submit` | 6 | Submit one copied surface snapshot to an authorized endpoint |
| `semantic_surface_read` | 7 | Poll one copied surface snapshot from an authorized endpoint |
| `port_declare` | 8 | Declare an export port and what everything leaving it carries |
| `endpoint_send` | 9 | Send one bounded value through a bond |
| `endpoint_receive` | 10 | Receive one bounded value, having stated what it is wanted for |

## What is *not* here, and why that is the point

There is no rite for deciding what a program may offer, for who may connect to
whom, or for what a value may be used. Those are decisions, and decisions
belong to people. A program holding `port_declare` can declare a port, but
only within an exposure somebody else wrote; holding it does not let the
program widen what it is permitted to offer.

This is the distinction the kit asks developers to hold onto, because it is
the one that makes Anomalous different from the systems they have used:

```text
a rite       something a program may DO
an exposure  something a person has DECIDED the program may offer
```

A program cannot grant itself the second by performing the first. Recorded in
`exec-anomalous/docs/adr/0176`.

## The five links

A value crossing from one program to another passes five separate checks, each
asking a different question of a different party. A developer building
anything that exchanges data will meet all five, so they are worth learning as
a set rather than discovering one refusal at a time:

| Link | Question | Who answers |
| --- | --- | --- |
| `expose` | May this program offer this at all? | a person, in advance |
| `emit` | May this leave the program? | the port's declaration |
| `connect` | May this flow from here to there? | the bond |
| `use` | Does the value permit this purpose? | the receiver's stated intent |
| `act` | May this actor do it unattended? | attendance |

The last is the one most systems have no word for. An actor that cannot be
seen and stopped by a person is not permitted to do things whose only cost is
that a person did not want them — which on a system where agents are
co-partners is a question that comes up constantly.

Specified in `exec-anomalous/specs/system/transaction-authority.md`.

## Status

The first eight rites are performed and proven against the running kernel. The
three link rites are implemented in the kernel with bounded tables and tests,
and **nothing dispatches to them yet** — they are reachable from the ABI and
not from a shipped vessel. This is stated in `dimension.nildata` under
`reach.specified` rather than left for a developer to discover, because an
interface that is declared and unreachable reads exactly like a working one.
