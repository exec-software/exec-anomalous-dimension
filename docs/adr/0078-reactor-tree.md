<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0078 · Project a typed Reactor navigation tree

Accepted for the hosted preview on 2027-01-01. Extends
[the application toolbox](0077-reactor-toolbox.md).

## Problem

The Reactor can browse applications and open desks. Clicking an
application should disclose what it contains even when its layout cannot
be placed. Dragging it requests a default layout. One card can also be
a complete default, and several desks may share a title. A command ID or
label cannot describe all these interactions.

## Decision

Project [the tree](../../code/anomalous.reactor/readme.md#navigate-the-reactor-tree)
from a live palette, its toolbox sections and the host's visible desk
tabs. Emit detached nodes in depth-first order. Each node has an opaque
ID, a parent ID and a typed payload. Reserve separate identities for a
custom view link and a direct desk link to the same tab. Omit empty
branches and keep ancestors of search results.

An application carries only a default-drop availability flag. Keep its
explicit default child separate from alternate shipped views. Expose
custom views, profile creation and atoms under their own groups. Desks
can appear independently of any catalogue entry. The host owns expansion,
navigation, authorization and dispatch. No node carries a live handle.

## Tradeoffs

The host walks parent links to draw the tree and keeps expansion state
by stable ID. This also lets it add other root groups without changing
placement commands. A new action kind requires a new typed variant and
host support. Desk IDs must be unique within the visible strip. The host
must refresh visibility and verify the selected desk on navigation.
Retiring the palette removes both branches on the next query.

## Verification

Run `DIMENSION_REACTOR_NATIVE=1 make reactor` against the staged kit and
`make package` for the source distribution. The checks cover typed
payloads, stable parents after filtering and reordering, shared titles,
an application without views, one-card defaults and atoms, unavailable
drops, optional desk navigation, detached changes and retirement.
