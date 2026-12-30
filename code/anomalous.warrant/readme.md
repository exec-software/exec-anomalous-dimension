<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.warrant

A warrant is authority to act. This dimension helps a program explain a
decision and decide whether to offer a remedy. All five public functions
are local. Only the host and kernel can grant or enforce authority.

Ny and Matrix import [one module](open.ny). C11 and C++20 programs include
[`anomalous.warrant/open.h`](open.h) and use the `anomalous_warrant_`
function prefix. Use the named constants in each language. Their numeric
values are internal to this vocabulary.

## Explain a refusal

`link_name` identifies the question a refusal answered. Each link requires
independent evidence. A permitted export can still be refused at its
destination or for the requested purpose.

| Link | Question |
| --- | --- |
| `expose` | May this program offer the operation? |
| `emit` | May the value leave through this port? |
| `connect` | May these two endpoints exchange data? |
| `use` | Does the value permit this purpose? |
| `act` | May this actor proceed unattended? |

The [manifest](dimension.nildata) lists the five decisions under
`reach.specified`. The matching constants name the links. Calling
`link_name` performs no policy check. The [native rite bindings](../anomalous.rite/readme.md)
let a Ny vessel request a port, send and receive. Only the supervisor can
admit exports, create bonds or authorize purposes. The guest cannot set its
own attendance through those operations.

## Preview an unattended action

`consequence_name` describes what the operation could cost if it went
wrong. `unattended_may` gives a conservative default for the application.
The [Matrix example](../examples/hello.matrix) queues outward work for review.

| Consequence | Local default | Example |
| --- | --- | --- |
| `arrangement` | Allow | Move a card |
| `preference` | Allow | Change a reversible surface preference |
| `execute` | Review | Start code |
| `outward` | Review | Send a message |
| `destructive` | Review | Delete work |
| `interrupt` | Review | Take focus from the current task |

The first five follow the kernel's actor policy. `interrupt` is an
additional kit classification because restoring focus cannot restore a
person's train of thought. Unknown link and consequence values return
`unknown`. An unknown consequence always needs review.

## Read a verdict

Populate `Verdict` from a trusted decision. Use `is_allowed` for its
outcome. Show `because` to explain a grant or a refusal. When refused,
offer a remedy only if the decision source explicitly indicates it can
be granted. `is_grantable` is false for an allowed verdict even if the
input carries a stale grantable flag. A nonempty remedy alone is
insufficient. The kit's `grantable` field is a local interpretation supplied
by the caller.

Attendance is an assertion. Use it to choose a default and require
independent authorization for consequential actions. If a label is
necessary, require it explicitly. Its absence provides no assurance.
