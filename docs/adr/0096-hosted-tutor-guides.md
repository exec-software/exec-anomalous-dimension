<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0096 · Bind Tutor guides to the person's current controls

## Context

An assistant can suggest a lesson. The host needs to distinguish that
suggestion from performing the action. Labels, screen positions and even
the same semantic action ID can outlive the control the person saw. A
queued activation must never complete a later step or a restarted guide.

## Decision

Ship [anomalous.tutor](../../code/anomalous.tutor/readme.md) as one
hosted Ny implementation for Ny and Matrix. The host seals a bounded
copy of reviewed guide editions and their ordered step editions against
its semantic action registry. Every step names a registered action.
Discovery returns detached listings. An assistant can suggest an ID
and version from this library. Only the host supplies the live session,
authenticates input and decides whether to offer or run an action.

Keep one mutable library per authenticated user and login, owned by a
serialized host. Assign a fresh generation on every seal. A request
selects one edition and waits for the current step's target. Reveal the
literal instruction only when the visible, enabled control belongs to
the same user and session. Match the instance ID, positive mount
generation and nonnegative revision from the control's presentation
stamp. A replacement may reuse the ID and begin again at revision zero.
A changed `instance_generation` invalidates the prompt even in that
case. Demand the same binding at completion together with a person-origin
activation carrying the ticket captured by the input dispatcher.

Tickets combine the generation with a nonwrapping sequence. Rotate the
sequence when starting, showing, withdrawing, advancing or cancelling.
An invalid current attempt withdraws the prompt without losing earlier
progress. An old ticket cannot affect a newer presentation. Retire on
exhaustion, logout, or before replacing the library. All aliases observe
the same terminal state.

## Tradeoffs

One active run per library keeps cancellation and queued events
unambiguous. A changed target needs explicit presentation again. Progress
is in memory only. The host must serialize updates, avoid generation
reuse and treat returned prompts as snapshots. Caller-supplied text
cannot prove the event came from a person. The host retains the library
and input callbacks and exposes only discovery and reviewed suggestions
to an agent. This module supplies no trusted input channel, rendering
service, action execution or kernel permission.

## Verification

Run `make tutor` and `DIMENSION_TUTOR_NATIVE=1 make tutor` with a Linux
LLVM SDK. The staged Ny and Matrix consumers check guide ordering,
detachment, hidden and disabled controls, changes of user, generation,
instance and revision, remount at revision zero, replay, cancellation and retirement. The
[interactive menu](../../code/examples/tutor.ny) checks an unavailable
command, both successful actions, cancellation and end of input. The
[Matrix fixture](../../code/examples/tutor.matrix) demonstrates a
simulated callback. Run `make kit` to check discovery, exact reach and
freestanding refusal. Run `make verify-package` for the offline archive.
