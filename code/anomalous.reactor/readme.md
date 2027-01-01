<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Place cards from installed applications

A single desk can hold Studio's editor, a Monitor reading and Fission's
guest status. The desk keeps its identity when someone adds a card from
a different package. The Reactor host can use one catalogue for the
person's menu and an assistant's search results, subject to the same
visibility rules. Give each session its own catalogue when those rules
differ.

```sh
./dimension palette code/examples/studio.nildata
./dimension palette code/examples/studio.nildata proofread
./dimension stage build/placement-include anomalous.reactor
make reactor
```

The second command finds `place.example.studio.preview` through a
discovery keyword. The CLI previews one declaration on an empty desk.
It does not check an installation. Use `./dimension reactor` with the
same declaration for the full package inventory, including headless
modules, properties and verbs.

For a persistent menu, use [the inventory host](../anomalous.inventory/readme.md)
to open a verified catalogue and retire it on replacement. The following
sequence also works with a host that manages its own installations.

## Build the menu

Keep the catalogue and palette objects inside the trusted Ny host.
Their fields are ordinary mutable data. Give the client only detached
rows. Accept the action kind and its stable ID, then resolve them against
the trusted host state. Never rely on a client-supplied title or position.

1. Call `open_catalogue()`. For each allowed installation, verify the
   executable separately and call `register_application` with its
   `reactor_package`. Supply the expected ID and version, declaration
   text and a fresh nonblank generation of up to 128 bytes. Preserve
   that generation until withdrawal, even across repeated menu opens.
2. Obtain an [active desk snapshot](../anomalous.desk/readme.md).
   Fill a `reactor_target` with the destination cell, remaining card
   and profile counts and unavailable module IDs. Include host policy,
   repeatability limits and any missing providers in that decision.
3. Call `open_palette` and pass the result to `palette_commands` with
   an empty query or search text. Disabled commands remain visible.
   Use `close_palette` on dismissal. A successful registration or
   withdrawal invalidates every open palette in the catalogue.

| Stable ID | Requested change |
| --- | --- |
| `create.<package>` | Create an empty personal desk associated with this package |
| `preset.<package>` | Place the default view when it has more than one card |
| `view.<package>:<view>` | Place a named alternate view |
| `place.<module>` | Add one card to the active desk |

Packages appear in registration order. A single-card default already
has a placement command. Headless modules offer none. Duplicate package
IDs and module IDs, invalid declarations, mismatched editions and
packages without cards fail registration. The catalogue holds at most
32 packages and 512 commands. It lives in memory. Use
`remove_application` with the exact installation generation on withdrawal
and `close_catalogue` at session end.

## Browse an application toolbox

Use the same live palette for the command list and the toolbox. Pass only
desk tabs the requester may see. For example, a trusted host that already
filtered its strip can render one section per installed application.

```ny
let palette = open_palette(catalogue, target)
let sections = palette_toolbox(palette, strip.tabs, query)
```

Each `reactor_section` keeps its package ID, title, `create_profile`
command and default action while search filters these child lists.

| Field | What the host receives | Selection |
| --- | --- | --- |
| `shipped` | `reactor_view` with title, view ID, command ID and enabled flag | Use the default action for `default_view_id` and the placement command for other views |
| `personal` | `reactor_profile` with desk ID, view ID and title | Close the palette and recheck the desk with the host's desk manager before switching |
| `tools` | A `desk_command` for each exposed card | Use its placement command |

Sections follow registration order. The default comes first, then other
views in declaration order. Cards and personal desks retain their input
order. Search uses the desk command word matching rules across package
IDs and titles, view names, tags and descriptions, personal desk names
and IDs, and card discovery terms. An empty query shows everything.
A retired palette returns no sections. The rows are detached snapshots.
Refresh the visible tabs for each query and dismiss the menu if visibility
changes.

For a package drop or **Return to default**, take the selected package ID,
obtain its freshly verified edition, and call
`resolve_default(palette, current, target)` under the same lock as other
placements. It consumes the palette and returns a `placement_plan` for
the marked default, or the first view if none is marked. A one-card
default shares its `default_command_id` with its card. Only the default
action preserves the shipped view ID and arrangement in this case.
A package with no shipped views has empty default IDs and
`default_enabled == false`. A layout that cannot fit retains its IDs
with a disabled action.

For a header drop into an existing Lambda tile, call
`place_lambda_default(palette, current, target, layout, prefix)` directly.
This optional adapter consumes the palette, resolves the default and
returns a candidate page and names table. The tile must match the shipped
arrangement even for one card. Dropping the card tool through
`place_lambda` can still place that card on a free field. A host that
wants the complete layout on a field must first provide a compatible
tile and a fresh target.

Both paths append cards. The host owns removal of any previous layout,
authorization, atomic publication and undo. A return to default that
replaces existing content needs a separate host transaction.

## Navigate the Reactor tree

```ny
let menu = open_palette(catalogue, target)
let nodes = palette_tree(menu, strip.tabs, true, query)
```

Pass a visible strip with unique desk IDs. The third argument adds an
independent **Desks** group, including desks with no installed application.
Pass `false` to show only **Applications** and its descendants. A personal
tab can appear as both a custom view and a desk, with distinct node IDs.

Each `reactor_node` carries `id`, `parent_id`, `title`, `package_id` and
a typed `kind`. An empty parent marks a root. Rows arrive in depth-first
order with each parent first. Use opaque IDs to retain disclosure state
across searches and reordering. Titles can repeat. A host can attach
additional roots under its own ID namespace.

| `reactor_item` variant | Host interaction |
| --- | --- |
| `Group` | Expand or collapse its children |
| `Application(can_drop)` | Click to expand. If enabled, drop the package to request its default |
| `DefaultView(view)` | Request the current default for the package |
| `ShippedView(view)` | Request a named alternate by its command ID |
| `CustomView(link)`, `Desk(link)` | Recheck the visible desk ID with the desk manager and switch to it |
| `CreateView(command)` | Request an empty personal desk associated with this package |
| `Atom(command)` | Request the exposed card |

The default appears once, directly under the application. Only alternates
appear under **Shipped views**. **Custom views** includes the create
action. **Atoms** lists the card commands. Search also recognizes group
labels such as `custom views` and `atoms`. Matching children retain their
ancestors and empty groups disappear. An application can still expand
when its default is unavailable or absent.

Treat rows as display snapshots. Never dispatch a node ID as a command.
Retrieve a fresh edition and target for the chosen action and use the
existing one-shot resolvers. Close the menu on navigation or dismissal.
Retired palettes return no nodes, including desk links.

## Select a workbench

A root workbench has its own view. Give its disclosure control a separate
hit target so selecting the title opens that view. Each named child can
carry its own application, action and view in a normal
[`desk_tab`](../anomalous.desk/readme.md#unibar-snapshot).

Give the trusted host a [visible strip](../anomalous.desk/readme.md) and
links between desk IDs. For example, `studio` can open a render view while
`rig` opens its animation tools.

```ny
let links = [workbench_link { child_id: "rig", parent_id: "studio" }]
let menu = open_workbenches(visible, links, query).unwrap()
let rows = workbench_rows(menu)

# After the user selects a row, recheck visibility under the desk lock.
let result = resolve_workbench(menu, "rig", current, current_links, drawer, layer)
if result.is_ok() then
    let selection = result.unwrap()
    # Publish selection.strip and selection.unibar together.
    # selection.root_id is "studio", selection.strip.active is "rig".
end if
```

An unlinked desk is a root. Every child must link to one visible root.
IDs must be unique. Missing endpoints, repeated links, cycles and third
levels fail before filtering. Roots and siblings follow the order of
the strip. Matching children keep their parent, and a matching root
includes its children. Use `row.tab.id` as the stable identity, even when
titles repeat. Each detached row also has `parent_id`, `has_children` and
`selected`. The empty parent ID identifies a root.

Keep the menu inside the host. Call `close_workbenches(menu)` to dismiss
it or before changing the query. A resolution attempt spends it even on
failure. Only shown IDs can be selected. Supply the latest visible strip
and links under the same lock as publication. Advance the generation
whenever visibility, identity, links or context change, including a
withdrawal followed by restoration. An invalid layer or drawer setting
also refuses navigation. The host owns authorization and layout storage.
This API only proposes selection and UNIBAR metadata.

See [ADR 0085](../../docs/adr/0085-workbench-strip.md) and
[the staged client](../tests/reactor.ny) for checks of both levels.

## Dispatch once

Authorize the requester separately. Under the host's desk lock, read
the current installation and target again. Pass them to
`resolve_placement(palette, id, current, target)`. It consumes the menu
even on failure. A change to the desk, owning package, view, generation,
page or link revision, focused card or atom identity, or destination
requires a fresh menu. Capacity and availability must allow the command
at both checks. A plan describes the change for immediate use inside
that transaction. Never accept a plan supplied by a client.

For a tool or alternate view on an existing Lambda page, call
`place_lambda` in the optional [placement adapter](../bridges/placement.ny)
without resolving the menu first. It performs the same check and returns the entire
replacement layout. Publish that result as a single undoable edit.
The original page and names survive a failure on any card. Supply
a fresh prefix that produces valid application instance IDs such as
`guest-7-atom-0`. A multi-card selection needs an existing tile with
the matching arrangement. Creating a new profile goes through the
host's separate desk manager.

The [Fission test](../tests/fission_placement.ny) shows the complete
call with a real declaration. Placement does not start a worker, grant
VM access or connect a port. The host still needs
[admission](../anomalous.admission/readme.md) for operations and
[wiring](../anomalous.wiring/readme.md) for data transfer. See the
[integration checks](../../docs/integrations.md#reactor-placement)
for the boundary between the SDK and the desktop.
