<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0077 · Group Reactor discovery by application

Accepted for the hosted preview on 2026-12-31. Extends
[one-shot placement](0016-reactor-placement.md).

## Problem

Dragging a package or returning to its default requires the developer's
chosen layout. The flat menu folds a one-card default into the card
command, losing the identity of that view. Display titles can coincide,
and a personal desk can share a shipped view's ID. Hosts need to search
all three kinds of content without granting new placement authority.

## Decision

Project [toolbox sections](../../code/anomalous.reactor/readme.md#browse-an-application-toolbox)
from the current catalogue and its palette. Retain the result of
`select_view` when registering an edition. Group by package ID and
use detached rows for shipped layouts, host-visible personal tabs and
exposed cards. Keep personal links in the host desk manager's namespace.
Use the existing search rules and keep the package actions on matching
sections.

Resolve the default through the same single-use placement checks as a
card or named view. Restore the registered view ID and arrangement on
the returned plan even when the command places one card. A package
without views has no drop or reset action.

The Lambda adapter resolves a package drop and passes it to the same
private placement routine as an individual command. It requires a
compatible tile even for a one-card default. A card selected as a tool
can still land on a free field. There is no public API to apply a
caller-supplied plan. Authorization, live desk navigation, removal,
atomic publication and undo belong to the host.

## Tradeoffs

A one-card command alone cannot distinguish a tool click from a package
drop. Hosts must retain the action type. This keeps command counts,
shortcuts and existing placement clients stable. Menus can show a
disabled default alongside available tools. Filtering does not reorder
the package catalogue. Personal links require the host to supply a fresh,
permission-filtered set of tabs and check the chosen desk at dispatch.

## Verification

Run `DIMENSION_REACTOR_NATIVE=1 make reactor` for strict VM and native
checks against the staged SDK. The cases cover same-title packages,
search by tag and card keyword, private desk links, detached edits,
missing views, a marked one-card default after another view, first-view
fallback, disabled placements, changed desk and edition, withdrawal
and single use. Run `make inventory` to exercise lifecycle checks through
the hosted inventory.

Use `DIMENSION_LAMBDA_NATIVE=1 make lambda` with a local Lambda checkout
to compare a two-card drop, an explicit one-card default, a wrong tile,
a free field and a stale menu. Run the [Oculus integration](../integrations.md#reactor-placement)
to compare the controller's commands and undo against real packages.
The split checkout uses Djinn's source selection and the OS gitlinks
for Oculus and Cleanup.
