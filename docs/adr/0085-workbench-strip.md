<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0085 · Select root and child workbench views

Accepted for the hosted preview on 2027-01-01. Extends
[Reactor navigation](0078-reactor-tree.md) and uses the
[desk strip](0018-desk-reordering.md).

## Problem

An application header discloses a package. A project workbench has a
view of its own and can also group named views. Selecting a child can
change the application and action shown by the UNIBAR. Names may repeat,
and a previously visible destination may have disappeared.

## Decision

Keep each workbench view in an ordinary host-visible `desk_tab`.
A separate set of child and parent desk IDs describes the hierarchy.
An unlinked tab is a selectable root. Allow a single level of children.
Validate the entire strip and every link before searching. A match in a
child retains the parent. Preserve root and sibling order from the strip.

The trusted host opens a [workbench snapshot](../../code/anomalous.reactor/readme.md#select-a-workbench)
for one query. Return detached rows. Consume the snapshot on dismissal
or any selection attempt. Resolve only a shown desk ID against a fresh
visible strip and parent links. Compare generation, selection, order,
membership, parent and tab metadata. Use `select_desk` and
`describe_unibar` to return a candidate strip, its active root ID and
the selected view's UNIBAR frame together.

## Tradeoffs

The host can use the same metadata for workbench tabs and the UNIBAR.
The two-level limit makes cycle and orphan checks local and avoids
recursive rendering. Validation and grouping scan the small visible
strip repeatedly. A change requires a new snapshot even if the requested
desk survived. The host must own the visibility decision, advance the
strip generation on intervening changes, and publish under its desk lock.
The SDK stores no layouts, launches no code and issues no grants.

## Verification

Run `DIMENSION_REACTOR_NATIVE=1 make reactor` and `make package`. The
staged client selects both levels, checks the selected action in the
UNIBAR and verifies private snapshots. It exercises child-first input,
equal titles, search, stale metadata, removed desks, changed links,
duplicate IDs, cycles, excessive depth and one-shot refusal.
