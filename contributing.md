<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Contributing to Anomalous Dimension

Read [`seed.md`](seed.md) first. It records what is built, what is unfinished,
and why — most proposed changes turn out to be an argument with something
recorded there, which is a fine thing to argue with, as long as the argument is
explicit.

## Local workflow

1. Run `./setup.sh` once. It builds the runtime around your clone.
2. Make the change, with a focused reproducer for anything that alters
   behaviour.
3. Run the checks below.
4. Update the documentation when behaviour changes, and `seed.md` when the
   shape of the project changes.
5. Run `git diff --check` before submitting.

## Checks

[Build both interfaces](readme.md#build-the-interfaces) with the NIL SDK.
Run the [permission example](readme.md#try-a-permission-check) and compare
the output with the two lines shown. For changes to host calls, report which
operations you exercised on Anomalous.

Keep generated artifacts under ignored directories. Do not commit build output,
binaries, local editor state, credentials, or test databases. The project
ignores live below the marker in [`.gitignore`](.gitignore); the baseline above
it is the corp standard and is not edited per project.

## Verify the artifact, not the source

Compiling is not working, and a declaration in the source is not a feature in
the build. Before claiming a change works, call the thing you built and read
what it actually prints. State what you ran and what it returned; if you did not
exercise a path, say that rather than implying you did.

## Decisions and scope

Architectural decisions are records, not comments in a pull request. Preserve
existing decision numbers and supersede rather than silently reinterpret.
Platform-level vocabulary needs a record before it enters the code — see
`exec-anomalous/docs/nomenclature.md`.

Experimental code belongs in clearly marked experimental areas. Document
platform and API boundaries with the evidence actually available, and do not
widen a release claim because a new declaration or test exists.

Nothing here is ever fully retired. A falsified approach is recorded as *this
implementation, at this scale, failed this way* — not as impossible. Keep the
record.

## Licensing and attribution

First-party contributions are made under this repository's
[MIT licence](license). Retain existing copyright and third-party notices, and
record the origin and licence of anything added in [`notice.md`](notice.md)
with its text under [`licenses/`](licenses).

Contributors are recognised in [`contributors.md`](contributors.md); you may add
your preferred name to the community section when submitting a contribution.
Company roles are drawn from
[`.execute/pages/corporate/roster.md`](.execute/pages/corporate/roster.md) and
are not edited per project.

## File naming

Repository file names are lowercase: `license`, `readme.md`, `contributors.md`,
`notice.md`, `seed.md`.
