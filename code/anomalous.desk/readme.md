<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.desk

The Uniscreen is the single root desktop surface. Its tabs select a live desk.
Read the selected application, action, layer and drawer placement from one UNIBAR frame.

**Hosted preview · v1-rc.1.** The kit includes this module in its pinned
catalog. Use `./dimension show anomalous.desk` from the kit root. [The manifest](dimension.nildata) records its
tested reach. It uses only the NIL standard library. The shell owns the
live controls, authorization, action dispatch and storage.

## Desk frames

Start with `empty_strip()`. It returns an empty `desk_strip` with an empty
active ID and generation zero. Pass the returned strip to the next operation.
Treat its public fields as read-only snapshots.

| Call | Result on success |
| --- | --- |
| `add_desk(strip, tab)` | Appends a tab in display order and selects it |
| `select_desk(strip, id)` | Selects an existing tab by its stable ID |
| `active_desk(strip)` | Returns a copy of the active tab, including its UNIBAR metadata |
| `rename_desk(strip, id, title)` | Changes the display title and keeps the selection and bindings |
| `move_desk(strip, id, target_index)` | Moves a tab to a zero-based final position and keeps the selection |
| `remove_desk(strip, id)` | Removes exactly one tab and returns a new strip with the next generation |

The host supplies a unique, nonblank `id` and a nonblank `title`. Titles may
repeat. The host also supplies `package_id`, `application`, `view_id` and
`personal`. An empty desk can leave all application and action strings empty.
If an application offers an action, supply both `action_id` and
`action_title`. Optional strings use `""` for absence. Whitespace alone
is invalid. The `personal` flag describes the desk and confers no rights.

Each change copies the tabs and advances `generation` by one. Selecting the
active tab or keeping a title leaves the generation unchanged. Unknown IDs,
duplicate IDs, missing labels and generation exhaustion return an error.
Reading an empty strip also returns an error.

`move_desk(strip: desk_strip, id: text, target_index: i64) -> Result<desk_strip, text>`
takes a position in the resulting strip. Moving `a` to slot 2 in
`[a, b, c]` yields `[b, c, a]`. The selected ID, application bindings
and relative order of the other tabs survive the move. A drop in the
same slot returns a detached copy with the same generation, even at the
counter limit. Reject an absent ID or an index outside `0..len-1`.
Compare the drag's starting generation with the current strip before
applying the drop. See [ADR 0018](../../docs/adr/0018-desk-reordering.md).

`remove_desk(strip: desk_strip, id: text) -> Result<desk_strip, text>`
preserves the order and metadata of the other tabs. Removing an inactive
tab keeps the active ID. Removing the active tab selects its right neighbor
when present, otherwise its left neighbor. Removing the last tab leaves
`tabs` empty and `active` equal to `""`. Add the next desk to that returned
strip so the generation continues. Unknown IDs, repeated removal and an
invalid active ID fail without changing the input.

The host handles unsaved work, revocation, control teardown and persistence.
Discard stale menus even when the same desk remains active. See
[ADR 0012](../../docs/adr/0012-desk-removal-and-free-placement.md).

Keep one current strip per canvas. Capture its generation and active ID
when presenting an action. Compare both against the current strip before
dispatch, even if the user has switched away and back to the same desk.
The host must check authority again for the requested action.

## Commands and shortcuts

Supply an ordered array of `desk_command` records. Each has a unique
nonblank `id`, a nonblank `title`, a display `group`, search `keywords`,
an `enabled` flag and a default shortcut (`key`, `mods`). The host owns
the catalogue, checks permissions and dispatches the chosen command ID.

| Call | Result |
| --- | --- |
| `bind_commands(commands, overrides)` | A detached catalogue with all requested bindings applied together, or an error |
| `search_commands(commands, query)` | Detached matches, including disabled commands |
| `command_for(commands, key, mods)` | The enabled command ID for that shortcut, or `""` |
| `shortcut_label(key, mods)` | A display label such as `Ctrl+Shift+P`, or `""` for an unbound or unsupported shortcut |

Each `desk_binding` matches one command by `id` and replaces its `key` and
`mods`. Use the ASCII code of a lowercase letter, digit, slash or backtick.
Add the modifier flags Shift (1), Ctrl (2), Alt (4) and Meta (8). Use
`key = 0` and `mods = 0` to remove a binding. Ctrl and Alt together are
unsupported. User overrides reserve bare slash for tooltips and
`Ctrl+Shift+P` for recovering the command palette.

Unknown or repeated override IDs and conflicting final shortcuts return
an error. Disabled commands retain their shortcuts. Two commands can
exchange shortcuts in a single call. The input arrays stay unchanged.

Search matches every whitespace-separated word anywhere in the title,
group or keywords, ignoring ASCII case. Exact titles come first, then
title prefixes, then other matches. Each group keeps catalogue order.
A blank query returns the whole catalogue.

## Inspect a desk

The host authorizes the caller and supplies the visible metadata.
`inspect_desk(strip, revision, link_revision, shapes, ports, wires)` returns
a detached `desk_snapshot` with the active tab, strip generation, page and
link revisions, and copies of the three arrays in input order. All three
counters must be nonnegative. An active desk can have no shapes.

Each `desk_shape` has a unique `atom_id`. Several atoms may share a
`card_id`. Supply both IDs, `module_id`, `package_id`, `title` and a short
display `state` as nonblank text. The `selected` and `staged` flags describe
the current view. `inspect_shape(snapshot, atom_id)` returns a fresh copy
of that atom's metadata or an error for an unknown ID.

Each `shape_port` belongs to a listed atom. Its nonblank `port_id` is unique
within that atom. A `desk_wire` names both endpoints by atom and port ID.
It runs from `"out"` to `"in"` with identical nonblank `content_type` names.
An output can serve several inputs. Each input can have one source across
connected and pending wires. A pending wire has `connected` set to false.
Inspection carries no readings or access grants and never connects ports.

## UNIBAR snapshot

Call `describe_unibar(strip, setting, layer)` with a `drawer_setting` and
either `"desktop"` or `"wiring"`. The returned `unibar_frame` contains
a detached copy of the active `tab`, the strip's `generation`, the supplied
`layer` and a `drawer_in_menu` flag. Read `frame.tab.application` and
`frame.tab.action_title` for the current labels. An empty strip, invalid
drawer setting or unknown layer returns an error.

The host chooses the layer and draws the controls. Changing only the
layer or drawer position leaves the strip's generation unchanged.

## Drawer and system inlays

`drawer_in_unibar(setting)` takes a `drawer_setting` with a lowercase
`edge` and an integer `anchor` in thousandths of that edge. Measure from
the left along a horizontal edge and from the top along a vertical edge.

| Edge | Anchors that place the drawer in the UNIBAR |
| --- | --- |
| `top` | 0 through 1000 |
| `left`, `right` | 0 through 499 |
| `bottom` | None |

All edges accept anchors from 0 through 1000 inclusive. Unknown edges or
out-of-range anchors return an error. Keep the original preference when the drawer folds into the menu. A lower
placement slides out from its own edge. The host draws one trigger.

`system_inlay(id)` resolves the exact IDs `activity`, `settings` and
`terminal` to the labels Activity, Settings and Terminal. Any other ID
returns an error. An inlay hosts the selected system tool on the Uniscreen without opening
another window or desk. Resolving a label has no effect on a running application.

## Verify the source preview

Run from the kit root with jq and a flat Linux NIL SDK with LLVM.

```sh
export NIL_SDK=/absolute/path/to/host-sdk
code/anomalous.desk/tests/contract.sh
```

The check compares the compiler's public functions with the manifest,
then builds and runs [Ny](tests/desk.ny) and [Matrix](tests/desk.matrix)
consumers on the VM and as native executables. It compares each pair of
outputs. To use the preview, supply [open.ny](open.ny) alongside the
consumer and `import anomalous.desk` in Ny or
`read everything from anomalous.desk` in Matrix.
