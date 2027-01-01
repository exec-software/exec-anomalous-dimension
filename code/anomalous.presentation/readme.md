<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.presentation

Describe one atom as the host currently presents it. The host can paint
a round dial, let the lower card receive clicks through the corners and
offer the same named control to a keyboard user or assistant. The logical
placement stays independent of that presentation.

Run `./dimension presentation` for the [Ny example](../examples/presentation.ny).
Run `make presentation` for the Ny and Matrix checks. This hosted preview
computes geometry and inspects metadata. The desktop supplies the renderer,
input provenance, focus, application state, permissions and dispatch.

## Describe the current frame

Use one pixel coordinate system across the projection. Each `atom_rect`
has `x`, `y`, `width` and `height`. Right and bottom are exclusive.
Origins are between −2³⁰ and 2³⁰ inclusive and each size is 1 through 2²⁰.
An `atom_surface` describes a single atom.

| Field | Meaning |
| --- | --- |
| `stamp` | An `atom_stamp` with a stable `atom_id`, positive mount `generation` and nonnegative presented `revision` |
| `placement` | Logical rectangle for persistence, snapping or arranging |
| `paint`, `interaction` | Independent `atom_shape` masks in the presented coordinate space. Only their intersection receives input |
| `framed` | Whether the host should show frame decoration |
| `header` | Optional `atom_header` with `title` and `bounds`. Static header text needs no action |
| `drag`, `resize` | Optional rectangles clipped by both masks |
| `visible` | A hidden atom receives no hits, focus or control actions |
| `controls` | Up to 64 semantic rows in focus traversal order |

The host must advance the revision before exposing any changed geometry,
visibility, control, action or enabled state. Use a fresh generation on
remount and never reuse a stamp. Keep the live surface private. Use
`inspect_surface(surface)` to validate and detach a snapshot. Filter
metadata for the viewer before sharing it. Visibility flags govern
interaction and do not conceal information included in that snapshot.

## Paint and pick

An `atom_shape` has a `kind`, a bounding rectangle in `bounds` and `cut`.
Use `shape_span(shape, y)` to get the covered interval from `left` inclusive
to `right` exclusive. Rows outside the shape return an empty interval.
The host can intersect each interval with its viewport before painting.

- `shape_kind.Rectangle` uses the full box and zero cut.
- `shape_kind.Circle` uses a square box, zero cut and a centre-of-pixel
  distance test. Session can centre a square of diameter twice the radius
  inside a larger placement, with no header or frame.
- `shape_kind.OpposingCuts` removes equal upper-right and lower-left
  triangles. Set `cut` to 1 through 40 and at most half either dimension.
  Pointer uses 40. The lower-right resize grip keeps its square corner.

Walk the current stack from front to back with `hit_test(surface, x, y)`.
Only `atom_hit.PassThrough` continues to the next atom. A visible control
takes precedence over resize, drag and body. Its result is `Control(id)`
or `Inert(id)` for a disabled control or label. The remaining results are
`Resize`, `Drag` and `Body`. Reject an error instead of clicking through
an invalid snapshot.

## Inspect and resolve controls

Each `atom_control` has a unique `id`, a semantic `title`, an `action_id`,
a `role`, `bounds`, and the flags `in_header`, `visible`, `enabled` and
`focusable`. IDs are 1–128 printable ASCII bytes without spaces. Titles
are nonblank single lines up to 512 bytes. The host supplies validated
text. Visible controls must fit both shapes in full and cannot overlap
each other. A header control must fit its declared header.

Use `control_role.Search` for a focusable live search, `Button` for an
icon or result, and `Label` for noninteractive text. A label is disabled,
has an empty action ID and cannot take focus. Give an icon a useful
title even when its text is visually collapsed. The host owns query
text and result updates. Keep result buttons outside the header by
setting `in_header` to false.

`focus_order(surface)` returns the IDs of visible, enabled, focusable
controls. A hidden or invalid surface returns an empty list. Before acting,
re-read the **current host surface** and call
`resolve_control(current, captured_stamp, control_id)`. This returns
a detached control or an error for stale, invalid, hidden, disabled or
missing controls. Recheck focusability for keyboard input. For a click,
also require the same control on press and release and reject intervening
occlusion or cancellation. The host authenticates input, consumes the
event once and authorizes the returned action separately.

See [ADR 0092](../../docs/adr/0092-atom-presentation.md) and the
[Matrix consumer](tests/presentation.matrix).
