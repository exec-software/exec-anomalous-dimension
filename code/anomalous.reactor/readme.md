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
Their fields are ordinary mutable data. An untrusted client receives
detached rows and returns only a command ID to the host.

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

## Dispatch once

Authorize the requester separately. Under the host's desk lock, read
the current installation and target again. Pass them to
`resolve_placement(palette, id, current, target)`. It consumes the menu
even on failure. A change to the desk, owning package, view, generation,
page or link revision, focused card or atom identity, or destination
requires a fresh menu. Capacity and availability must allow the command
at both checks. A plan describes the change for immediate use inside
that transaction. Never accept a plan supplied by a client.

For an existing Lambda page, call the optional
[placement adapter](../bridges/placement.ny) **instead of** resolving
the menu first. It performs the same check and returns the entire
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
