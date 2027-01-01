<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.tutor

Tutor walks a person through a guide using the host's semantic action
IDs. An assistant can suggest a known guide by ID and version. The host
shows the instruction beside the matching control. Only a person using
that control can complete the step.

## Try the menu

From the kit root with `NIL_SDK` set to a flat Linux SDK, run the
[interactive Ny example](../examples/tutor.ny).

```sh
mkdir -p build
./dimension build code/examples/tutor.ny build/tutor.nil anomalous.tutor
"$NIL_SDK/nilinterpreter" --strict-bounds --no-ai build/tutor.nil
```

Type `open` and then `close`. An unavailable command leaves the same
instruction on screen. Type `cancel`, submit an empty line or close
input to stop. This example operates a local menu in memory. Its terminal
can accept piped input and cannot authenticate the person.

The [Matrix example](../examples/tutor.matrix) imports the same module
with `read everything from anomalous.tutor`. It supplies a simulated
button and input event to check completion and replay.

## Connect a trusted host

Keep the library inside one serialized host session. Ny class aliases
share state. Never send the class, its fields or a ticket to an agent or
accept a library, a control or an input event from a package. Host code
owns identity, policy, provenance and the lifetime of each view. Treat
instructions as literal text. Tutor has no API for coordinates, scripts,
dispatching actions or granting permissions.

1. Call `seal_tutor_library(current, actions, guides)` with a
   `tutor_session` containing the authenticated `principal_id`, the
   current `session_id` and a positive host-issued `generation` that is
   never reused. Supply the registered semantic action IDs and the
   reviewed editions of each guide and step. Check `status == "sealed"`
   before retaining `library`. A rejected seal returns an inert library.
2. Publish the detached listings from `tutor_catalog(library)`. The host
   can accept a suggestion containing only a known guide ID and version.
   After applying its suggestion policy, pass those values with the live
   session to `request_tutor(library, current, guide_id, version)`.
   Refuse a stale suggestion after a session change. An active guide
   cannot be displaced by another request.
3. Use the returned action ID to find the current target in the host's
   own semantic registry. A waiting step has no instruction to display.
   Call `present_tutor_step(library, ticket, control)` with an enabled,
   visible control for this person and session. Render the returned
   instruction next to that exact control. Retain the **returned** ticket
   for this presentation. Bind it when input occurs, never later when a
   queued event is delivered.
4. Recheck presentation on every relevant UI change. Hide the prompt
   when the target disappears or the call fails. A changed instance, mount
   generation or revision withdraws the binding. `tutor_prompt(library)` gives the
   current progress, action and ticket without rendering old text. Use
   the new waiting ticket to explicitly show a replacement control.
5. In the trusted input callback, independently resolve the current
   control and call `complete_tutor_step(library, control, event)`.
   The event must record the presentation ticket, origin `person`,
   principal, session, action, instance, mount generation and revision
   observed at input.
   Check action permission and success in the normal host dispatcher.
   A match advances exactly one step. An invalid attempt with a current
   ticket spends the presentation and leaves that step waiting. A stale
   ticket cannot change a newer prompt.
6. Call `cancel_tutor(library, ticket, current)` when the person stops.
   Completion and cancellation both end the run. Either permits a new
   request with fresh tickets. Call `retire_tutor_library(library)` on
   logout or before changing the guide library, action registry or user.
   Revocation applies to all aliases. Seal a new generation before reuse.

Copy the current control's instance ID, positive mount generation and
nonnegative revision into both the control and the activation. Each new
mount needs a fresh `instance_generation`, even when it reuses the ID
and starts again at revision zero. Advance the revision for changes
that affect routing, visibility or availability. Serialize the
input check with those changes. If the host cannot provide a fresh
observation, withdraw the prompt and cancel the run.

## Bounds and verification

A library admits 1–256 unique registered actions and 1–32 guides, each
with 1–32 steps. Each guide ID has one current version. Step IDs are
unique within that guide. Both versions are positive integers. IDs use
1–128 ASCII bytes, starting with a letter or digit and then letters,
digits, dots, hyphens, underscores or colons. Titles and instructions
are nonblank, single-line UTF-8, limited to 128 and 512 bytes respectively.

Run `make tutor` for both language consumers and the menu transcripts.
Use `DIMENSION_TUTOR_NATIVE=1 make tutor` with a compatible LLVM SDK to
compare the strict VM and native output. The [Ny checks](tests/tutor.ny)
include stale tickets, replay across requests and generations, hidden
controls, remounts at revision zero, cancellation and retained aliases.

See [ADR 0096](../../docs/adr/0096-hosted-tutor-guides.md) for the
session model and the limits of the host contract.
