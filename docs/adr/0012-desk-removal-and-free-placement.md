<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0012 · Close a desk and place a card on a personal field

Accepted for the hosted desk and application previews on 2026-12-27.

## Context

Photon presents several workspaces as desk tabs. Rebuilding the strip
from scratch when closing a workspace could reuse a generation and leave
a previously displayed Reactor action looking current. Photon also needs
to display a page on Lambda's free-positioning surface while shipping a
portable default view.

## Decision

Expose `remove_desk(strip, id)` in [anomalous.desk](../../code/anomalous.desk/readme.md).
Return a detached strip in the original order, advancing the generation
once. Preserve the selection on a background close. When the selected
desk closes, prefer the tab immediately to its right, then the one to its
left. Closing the only desk leaves an empty strip with the new generation.
Reject an unknown or ambiguous removal, a missing selection or a counter
that cannot advance. The host owns the current strip and must validate
the generation before applying an input event.

Keep the four shipped tile arrangements in `anomalous.application.preview1`.
Lambda defines free positioning as a cell kind (`kind_field`). Its tile
kind (`kind_tile`) uses `stack`, `columns`, `grid` or `hex`. Photon can
ship a one-card stack and the host can separately resolve the Reactor
command `place.org.anomalous.photon.page` on a field. Lambda chooses the
card's geometry and stacking order. Reject `free` in a shipped tile with
a diagnostic that identifies where free positioning belongs.

## Tradeoffs

The host can keep an empty canvas or open a replacement desk. A background
close invalidates an outstanding menu even if its visible content did not
change. Host code must decide how to save unsaved work, retire grants and
dispose of controls. Desk removal does none of those things. Free placement
preserves the user's layout while a package cannot prescribe floating
coordinates in the current schema.

## Verification

Run `make kit applications reactor` with the core SDK. Check
`./dimension reach anomalous.desk remove_desk` for `proven`. The tests
exercise final removal, detached tabs, overflow and stale menu refusal.
Both `reactor` and `palette` reject a package declaring `free` before
printing any commands.

With an LLVM SDK, run `code/anomalous.desk/tests/contract.sh` to compare
Ny and Matrix in the strict VM and native executables. Set `PHOTON_ROOT`
and `LAMBDA_ROOT` as described in the [integration guide](../integrations.md#reactor-placement)
and run `DIMENSION_REACTOR_NATIVE=1 make photon-placement reactor`.
The [placement check](../../code/tests/photon_placement.ny) reads only the
declaration from Photon. It checks the two different layouts using
Lambda's actual host code. It neither starts the browser nor grants
navigation authority.
