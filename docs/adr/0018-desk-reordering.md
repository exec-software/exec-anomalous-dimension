<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0018 · Move a desk by stable ID and final position

Accepted for the hosted desk preview on 2026-12-28.

## Context

Photon lets someone drag a workspace to a different position. Removing
and adding a tab changes the selected desk and can advance the generation
twice. Editing an array in place can change a retained menu's frame.

## Decision

Expose `move_desk(strip, id, target_index)` in
[anomalous.desk](../../code/anomalous.desk/readme.md). The index starts
at zero and names the destination in the final order. Keep the active ID
and all tab metadata. Copy every tab, shifting only the intervening ones.
A real move advances the generation once. Dropping a desk back into its
own slot still produces a detached copy and keeps the generation.

Refuse a missing or ambiguous source or selection, a blank tab ID,
an out-of-range slot, a negative generation or an increment that would
overflow. The host must compare the drag's starting generation with its
current strip and translate pointer coordinates before calling the kit.

## Tradeoffs

Each call copies the strip, even on a same-slot drop. Host code can wait
until release to commit the move. A real change invalidates a previously
displayed Reactor menu even if its active desk survived. Reordering
does not dispatch an action, move a live control or grant access.

## Verification

Run `make kit applications` and check that
`./dimension reach anomalous.desk move_desk` prints `proven`.
Run `code/anomalous.desk/tests/contract.sh` with an LLVM SDK to compare
Ny and Matrix under the strict VM and native runtime. With Photon and
Lambda [configured](../integrations.md#reactor-placement), run
`DIMENSION_REACTOR_NATIVE=1 make photon-placement reactor` to check both
drag directions, detached results, invalid positions, generation limits,
a stale menu after a reorder and a fresh one after a same-slot drop.
