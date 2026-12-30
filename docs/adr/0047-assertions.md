<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0047 · Diagnose failed assertions on the vessel console

Accepted on 2026-12-29. Extends [termination](0043-program-termination.md).

## Problem

C and C++ ports routinely include `<assert.h>` or `<cassert>`. The target
needs its own failure path because hosted assertion handlers rely on
process and signal services. An assertion may have a long source path,
and a single console write holds at most 511 bytes.

## Decision

Define the assertion macro on each inclusion according to `NDEBUG`.
Evaluate an enabled expression once. A disabled assertion expands to a
void expression without evaluating or resolving the argument. Support
commas inside compound literals in C23 and template arguments in C++26.
Use the middle operand of Clang's `__builtin_choose_expr` to require one
C23 expression. Even an unevaluated duplicate could define a local
structure tag twice. The builtin also works inside external inline functions.

On failure print the source location, function and expression to standard
error. Split long UTF-8 diagnostics at character boundaries. Use the same
`abort` path as other abnormal terminations. Resolve the helper through the
existing library selection so programs with only disabled checks pay no
diagnostic code cost.

## Tradeoffs

The diagnostic shares the task's console budget and may be incomplete if
the budget runs out. The task exits through Ny with status 70. It cannot
deliver a signal or run normal exit handlers.

## Verification

Run `make cc-assert` with a large-capable OS checkout. Check repeated
inclusion, side effects, invalid macro arguments, the disabled object and
link, and a multi-record diagnostic. Verify that C and C++ failures skip
registered cleanup and that subsequent successful tasks run it normally.
Use `./code/tests/cc-assert.sh --link-only` to omit the boot.
