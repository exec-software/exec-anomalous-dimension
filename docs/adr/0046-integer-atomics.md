<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0046 · Qualify lock-free integer operations in one task

Accepted on 2026-12-29. Extends [GNU project headers](0042-gnu-project-headers.md).

## Problem

Clang can emit inline x86-64 operations for 32-bit C atomic integers.
Including the GNU C++ header also declares a long double constructor
that needs registers outside the general-registers-only vessel profile.

## Decision

Keep Clang's C header and the GNU 13 and 14 integer implementations.
For the optional GNU profile, replace just the long double specialization
with an incomplete declaration in the temporary header overlay. Verify
the expected definition occurs once. Rewrite dependency rules to refer
to the installed header. Keep the original compiler target flags.

## Tradeoffs

The header transformation depends on the vendor source layout. A change
in that layout requires review. The tests qualify single-task operations
on lock-free 32-bit integers. They give no guarantee about blocking waits,
other atomic widths, contention or thread synchronization. The kit provides
no scheduler, TLS or fallback atomic runtime.

## Verification

For each supported GNU installation run `make cc-gnu` and
`ANOMALOUS_TEST_GXX=1 make cc-data-guest`. Check the dependency paths,
incomplete long double type, exchange, load, fetch-add and both outcomes
of compare-exchange. Compare both memory layouts against Linux and verify
the initial values return after the previous task changes them.
