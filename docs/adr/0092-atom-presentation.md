<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0092 · Describe the presented shape and controls of an atom

Accepted for the hosted preview on 2027-01-01. Extends the
[desk model](../../code/anomalous.desk/readme.md).

## Problem

A stored rectangle can contain transparent margins. Treating the entire
rectangle as an input target prevents reaching the card underneath.
Drawing a frame over a header control can also turn a search click into
a drag. A keyboard user or assistant needs to find that same control
without reverse engineering its pixels. A delayed action can refer to
a different card after a remount.

## Decision

Expose [anomalous.presentation](../../code/anomalous.presentation/readme.md)
as an independent hosted dimension. Keep the logical placement, painted
shape and interactive shape separate. Express geometry in one projected
pixel space. Use the same half-open scanline rule in the painter and hit
test. Input reaches only the intersection of paint and interaction.

- Plain rectangles retain all their pixels. A circle uses a square
  bounding box. For local pixel indices `i, j` and side `d`, include
  the pixel when `(2i + 1 − d)² + (2j + 1 − d)² ≤ d²`. Binary search
  finds the first covered column, then reflection gives the other edge.
- For opposing cuts, follow the [Oculus frame rule](https://github.com/exec-software/exec-anomalous-grimoire-oculus/blob/17a9db95d3717f3fa82df877d323528b068760f0/src/oculus/guest/card.ny).
  On row `y`, the left inset is `max(0, cut − (height − 1 − y))`
  and the right inset is `max(0, cut − y)`. Pointer uses 40 pixels.
  The upper left and lower right remain square.
- Framing is independent of shape. A header can carry a title without
  an action. A control has an ID, title, role, geometry, availability
  and focus policy. Buttons and searches name an action. Label rows
  have none. The host owns the current query and result data.
- Visible controls must fit both masks and be mutually disjoint. Their
  hits take priority over resize, drag and body. Disabled controls
  still consume the point. Only explicit pass-through can reach lower
  layers. An invalid projection cannot grant focus or resolve an action.

The host assigns a fresh atom generation on each mount and advances the
revision for each semantic or geometry change. Inspect a detached snapshot,
then resolve a selected ID against the current trusted surface and the
captured atom, generation and revision. This check does not authenticate
input, authorize a command or suppress replay. The host must enforce
visibility across layers, press and release, event lifetime, focus and
permissions under its own synchronization.

## Tradeoffs

One contiguous span per row supports these three convex shapes. Disjoint
paths, arbitrary masks, transforms and partial control clipping are outside
this contract. Fixed bounds on coordinates, extents, names and control
counts limit arithmetic, allocation and traversal even for invalid inputs.
The scanline query allocates no bitmap. Validation rechecks public records
on use because Ny callers can modify a copy. The contract adds no guest
ABI, renderer, saved layout field or keyboard event source.

## Verification

Run `./dimension presentation`, `make presentation` and
`DIMENSION_PRESENTATION_NATIVE=1 make presentation` on a Linux LLVM SDK.
The [Ny checks](../../code/anomalous.presentation/tests/presentation.ny)
compare circle spans with independent pixel tests, exercise both sizes of
Pointer, and check the exact Session grip. Session centres its dial on
the placement with radius `floor(min(width, height) / 2) − 8`. The
36×36 grip ends exclusively at the centre plus `floor(707r / 1000)`
on each axis. Check Keyboard as a live search and a collapsed icon with
the same accessible title. Exercise a separate result button, disabled
and hidden controls, clipped bounds, stale revisions and remounts.
The [Matrix checks](../../code/anomalous.presentation/tests/presentation.matrix)
construct the same public types and inspect all five operations.
These are headless contract checks. Real desktop input and rendering
remain the responsibility of the consuming host.
