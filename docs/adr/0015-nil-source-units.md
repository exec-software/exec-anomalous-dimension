<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0015 · Build Dimension with a split NIL Framework checkout

Accepted for the hosted kit on 2026-12-28.

## Context

At `exec-software/exec-nilf` revision `7666887`, 21 source units have
their own repositories. An ordinary clone leaves those directories
unpopulated. A complete Linux SDK still exposes its tools at the root.
Recent project drivers bundle programs by default, while Execute, the
graph worker and the workbench need bytecode for a chosen interpreter.
The compiler also diagnoses ambiguous function names shared by the
Lambda catalogue and lattice.

## Decision

Keep the existing SDK and freestanding runtime pins. Prefer an explicit
`NIL_SDK`, then a local installation, then a built SDK in
`.execute/runtime/exec-nilf` or the older `exec-nil-framework` checkout.
When a fetch is needed, clone the framework recursively into a temporary
directory and move it into place only after Git checks out the parent's
gitlinks. Never advance source units to their branch tips. Leave existing
checkouts untouched, including incomplete ones. Report the command to
initialize missing units or build the SDK. Offline setup never clones.

Probe `nilbuild --help` for `--no-bundle` when a consumer needs loose
bytecode. Build from source and run with the same SDK. Select catalogue
and lattice functions by module. Keep Web and WebView opt-in and resolve
each explicit source path before the renamed sibling and legacy sibling.

## Tradeoffs

The first source fetch is larger. It follows the framework default branch,
so use a prebuilt, pinned SDK to reproduce a particular toolchain. A source
checkout still requires the separate SDK build. Driver capability detection
depends on the published CLI help. This change makes no promise of bytecode
interchange across SDKs or of a hosted provider in a freestanding guest.

## Verification

- Run `./code/tests/bootstrap.sh`. Its file-only Git fixture advances a
  component after the parent is pinned, checks the recursive clone, and
  leaves an incomplete checkout unchanged. It tests both web layouts.
- Run `NIL_SDK=/absolute/sdk make verify-package` with the pinned SDK
  (`167ae3a`) and a Linux LLVM build from `7666887`. Each run compares
  archives, installs twice offline, runs both Execute tools and tests the
  extracted kit.
- With Lambda `c6ee778` and the corresponding application declarations,
  run `make lambda fission-placement photon-placement`. On the LLVM SDK
  set `DIMENSION_LAMBDA_NATIVE=1 DIMENSION_REACTOR_NATIVE=1` to compare
  native and VM results.
- With a matching [hosted provider](../../code/anomalous.html/readme.md#build-and-verify)
  and renamed siblings, unset both source overrides and run
  `xvfb-run -a dbus-run-session -- make html-https`.
