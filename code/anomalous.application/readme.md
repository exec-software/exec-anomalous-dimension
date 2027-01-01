<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.application

A hosted Ny and Matrix preview of Lambda's package model. One package can
offer several blocks. Each block describes what a person, another block or
an agent can ask it to do. Only the blocks that declare a surface appear
on the desktop. A view describes one arrangement of cards.

## Try the examples

Run these commands from the kit root after offline setup.

```sh
./dimension reactor code/examples/studio.nildata
./dimension reactor code/examples/studio.nildata proofread
mkdir -p build
./dimension build code/examples/studio.matrix build/studio.nil anomalous.application
.execute/toolchain/nil-sdk/bin/nilinterpreter --no-ai build/studio.nil
```

[Studio](../examples/studio.nildata) ships Editor, Preview and a headless
export action. Searching for `proofread` finds Preview. Dropping the package
selects the two-card editing view. Selecting `focus` places only Editor.
The [Matrix consumer](../examples/studio.matrix) requests a plan for
`export-text` in one instance of one workflow. The plan retains both
`note.read` and `text.export`. No export takes place.

[Tools](../examples/tools.nildata) has no card or layout. Its
[Ny consumer](../examples/tools.ny) binds one known, pure function in the
host. It checks the argument shape and requested capabilities before calling
the function. The command below prints `3`.

```sh
./dimension build code/examples/tools.ny build/tools.nil anomalous.application
.execute/toolchain/nil-sdk/bin/nilinterpreter --no-ai build/tools.nil -- "one two three"
```

## Public operations

| Operation | Result |
| --- | --- |
| `open_application(source)` | A checked NILData value or an error. Reads data without loading code. |
| `discover_modules(application, query)` | Stable IDs in declaration order. Search covers discovery text, keywords, property names and descriptions, verbs and port types. A package match includes all its modules. |
| `select_view(application, view_id)` | Named view or an error. Empty ID chooses the declared default, then the first view. A headless package has no implicit layout. |
| `compatible_ports(producer, output_module, output_port, consumer, input_module, input_port)` | True for an output and an input with an exact type match, including across packages. |
| `plan_module(application, module_id, context_id, instance_id)` | Package ID and version, module, context and instance IDs, surface, required capabilities and whether a port is needed. Works for modules that have no verbs. |
| `plan_property(application, module_id, property_name, context_id, instance_id)` | The owning module plan, property name, type and public description. No stored value or permission. |
| `plan_port(application, module_id, port_id, context_id, instance_id)` | The owning module plan plus the port ID, input or output direction and exact content type. |
| `plan_invocation(application, module_id, verb_id, context_id, instance_id)` | Package, module, verb, context, instance, combined requirements, port requirement and result type. |
| `matches_arguments(application, module_id, verb_id, arguments)` | True for an object with exactly the required keys and types. Pass an empty object for an argument-free verb. |

Pass the checked value from `open_application`. The host owns instance and
context identity. Two placements of one block may share a context or use
separate contexts. A context can also scope [settings](../anomalous.settings/readme.md).
The host must obtain that scope independently of caller-supplied metadata.

## Find a declared property

`./dimension reactor code/examples/studio.nildata theme` finds the editor
and prints the declaration of its `theme` string. Use `plan_property` with
the owning module and a host-selected placement. The optional
[properties dimension](../anomalous.properties/readme.md) checks that
declaration against a separate host rule before using scoped settings.

## Plan a port-only card

Monitor offers CPU and memory readings through ports. Both modules name
their output `usage`. Ask for a port in its owning module and keep its
context and instance with the answer.

```ny
let output = plan_port(monitor, "org.anomalous.monitor.cpu", "usage", "review", "card-1")
if output.is_error() then return 1 end if
let card = output.unwrap().owner
```

Here `monitor` is the result of a successful `open_application`. The
card requests `system.metrics.read`. The host still needs to authorize the
specific worker and establish any bond. The content type alone says
nothing about permission. For headless work, `surface` is empty and the
same module planning rules apply. A verb can add requirements without
changing the base module plan. For a trusted host, [wiring](../anomalous.wiring/readme.md)
checks a direct connection between two card instances. `make consumers`
checks Monitor, Signal and Antimatter Next with [Lambda](../../docs/integrations.md).

## Preview declaration

Use NILData 1 and `schema is "anomalous.application.preview1"`. Unknown
fields are refused. A declaration is bounded to 64 KiB, each collection
to 64 entries, each identifier to 64 ASCII bytes and each display string
to 512 bytes. Identifiers use lowercase dotted components. Each component
starts with a letter and may contain digits, hyphens and underscores.

- Supply `id`, `title`, `description`, `by`, `version` and nonempty `modules`.
  Use a reverse-domain package ID. Each module ID starts with the package
  ID and a dot. The author field is display metadata.
- Each module has `discovery` with `title`, `description`, `keywords` and
  optional `category`. Omit `kind` for headless work. The other kinds are
  `card`, `bar`, `backdrop` and `buffer`. A package may request one bar action.
  Optional `repeatable` describes the author's intent. Enforcement of
  instance limits belongs to the host.
- Declare at least one verb or port. Each verb has `id` and `description`.
  Optional `takes` names inputs, `gives` names a return type and `requires`
  lists capability names. Module `properties` and verb `takes` are maps
  from identifiers to objects with `description` and `type`. Supported
  types are `string`, `number` and `boolean`. Each declared input is required.
- Each port has `id`, `title`, `direction` (`in` or `out`) and an `accepts`
  array containing one content type. The bridge has one native type slot
  per port. There are no automatic conversions.
- Module `requires` can supply `capabilities` and `requiresPort`.
  A verb adds requirements to those of its module.
- Optional `views` supply `id`, `title`, `description` and `lattice`.
  One view may set `default` to true. Optional `tags` describe the layout.
  A lattice here is a single tile with `arrangement` set to `stack`,
  `columns`, `grid` or `hex` and an ordered `modules` array of distinct
  declared card IDs. Personal layouts are host data. A package claiming
  `mine` is rejected. Free positioning uses a host-owned Lambda field.
  A one-card application can ship a `stack` and expose its card for
  placement on that field. A shipped `arrangement` of `free` is rejected.
  See [ADR 0012](../../docs/adr/0012-desk-removal-and-free-placement.md).

## Lambda integration

The optional [Ny bridge](../bridges/lambda.ny) uses Lambda's own manifest
checker, Reactor catalogue and lattice operations. `open_lambda(source)`
returns the original declaration alongside the projected package. Only
cards enter the atom catalogue. `lambda_view(source, view_id)` constructs
an independently checked page. Pass an empty ID for the default. Buffer
exposures are explicitly refused by this version of the bridge.

```sh
LAMBDA_ROOT=/path/to/exec-lambda make lambda
DIMENSION_LAMBDA_NATIVE=1 NIL_SDK=/path/to/oculus-host LAMBDA_ROOT=/path/to/exec-lambda make lambda
```

The first command checks the hosted interpreter. The second also assembles
and links a Linux executable and compares its result. The pinned kit SDK
supports the interpreter route. Native record arrays need the newer host SDK.

These operations produce data for a host. They do not install an image,
render a live card, create a bond, prove caller identity or grant permission.
The [decision record](../../docs/adr/0002-application-packages.md) lists
the remaining production requirements.

## Card settings and repeated launches

Try `./dimension reactor code/examples/card-settings.nildata "keyboard preferences"`.
The [Keyboard sample](../examples/card-settings.nildata) declares this
optional field on a card.

```text
settings is an object
  title is "Keyboard preferences"
  route is "inline"
  action is "preferences"
end object
```

Use `inline` to swap the card's content, `overlay` for a layer above it or
`uniscreen` for the host's separate settings surface. Retain the live card
and restore its content and focus on return. The action must be a local
verb with no required arguments. The [Matrix example](../examples/card-settings.matrix)
calls `plan_card_settings(application, module_id, context_id, instance_id)`.
The result carries the title, route, package version and full `action`
invocation. Check its requirements and authorize it separately. When a
property is already bound, use [resolve_card_settings](../anomalous.properties/readme.md)
for a fresh host check.

For an ordinary launch use `plan_card_launch(application, module_id, context_id,
current_id, fresh_id, alternate)`. Supply the current instance for this
package edition, module and context, or an empty ID if absent. Supply a fresh
ID for a start. The result contains an owner and a disposition.

- `focus` selects a live card with explicit `repeatable is false`.
- `start` proposes the first instance or an ordinary repeatable launch.
  Omitted repeatability imposes no single-instance preference.
- `alternate` proposes a separate instance when a live card exists and
  the host has explicitly authorized an alternate launch.

Only the host may supply the alternate decision or authoritative instance
IDs. Validate live ownership and reserve IDs under the host's launch lock.
These plans neither admit nor launch an app. See [ADR 0095](../../docs/adr/0095-card-settings.md).
