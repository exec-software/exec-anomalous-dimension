<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Building against other Anomalous projects

Use the [external workbench](../readme.md#restore-a-desk-in-an-external-project)
to exercise application discovery, desk selection and durable preferences
together. The compatibility checks below use separate runtimes. None
changes the installed SDK or grants an application permission to run.

## Execute and Djinn

The [project manifest](../code/examples/nil.project.nildata) uses
`nil.project.v1` with a project name, entry point, `includePaths` and
`outputDirectory`. Stage a new include directory from the kit root.

```sh
./dimension stage "$project/dimensions" anomalous.application anomalous.desk anomalous.settings
```

Use regular files. The module resolver maps a dotted module name to a
nested path. The kit's authoring directories use a different layout.
The staging command checks the requested pins and compiler reflection
before copying. Choosing a fresh output directory prevents accidental
mixing of editions.

For a development project already managed by Djinn with a local
`.execute` directory, point `DJINN` at the trusted CLI and run the checks
on a synthetic project.

```sh
"$DJINN" check --project "$project"
"$DJINN" build --project "$project"
```

The Djinn check used a separate synthetic Matrix entry and a Ny module
under `dimensions/anomalous/sample.ny`. Its audit refused an in-project
symlink. The shipped workbench uses `nilbuild` directly. A project can
use `projectReferences` for local projects. Git dependencies identify
the name, Git source and one tag or commit. A `nil.package.v1` library
publishes `importPaths`. None of these build fields authorizes a verb.

## Lambda, desk and profiles

- `make lambda` checks the projected manifest and Reactor search against
  Lambda's own sources. The interpreter at `167ae3a` passed. Native
  compilation of the same bridge requires record arrays. With Lambda at
  `4d53730`, Linux host SDKs `d4441ae` and `dfd0800` both matched the VM.
  Set `DIMENSION_LAMBDA_NATIVE=1` and `NIL_SDK` for the native comparison.
- `make consumers` additionally reads Monitor and Antimatter Next from
  their own checkouts. It checks the CPU and memory cards, metric access
  requests, three Next layouts, conversation ports and the headless
  interface preference. It refuses an undeclared send action. Only package
  data crosses this boundary. These checks neither run the worker nor
  start a chat. The two applications remain independently versioned.
- A tab's `id` identifies a live desk. A package ID and view ID identify a
  reusable layout. A title is mutable. A host must recheck desk generation
  and active ID before routing an action. Drawer settings use an edge and
  an anchor from 0 through 1000. See [desk](../code/anomalous.desk/readme.md).
- For independent modules such as system monitor cards, let the trusted
  host resolve and supervise the worker. A discovery record cannot specify
  the executable, restart policy or permission to inspect another process.
- The workbench uses separate contexts for `default`, `a2e` and
  `named.review`. Antimatter Next can isolate its own profiles the same
  way. It should keep a large layout in private storage and save a compact
  versioned reference in a setting. Check the reference and the caller's
  access again on every resolution. This is an integration pattern. The
  workbench does not load Antimatter or verify a Reliquary.

From the kit root, supply either checkout override if it is not a sibling.

```sh
LAMBDA_ROOT=/path/to/exec-lambda ANTIMATTER_ROOT=/path/to/exec-antimatter-next make consumers
```

## Native Linux presentation

The optional [HTML preview](../code/anomalous.html/readme.md) ships as
source. It needs the mount-capable host SDK, external web sources and a
trusted WebKitGTK provider. The tested combination was Oculus host
`d4441ae`, web `082af3a` and WebView `90f953f`. The VM and native client
both passed standalone and embedded browser checks on an isolated Linux
display. No provider binaries are distributed. A host must verify the
private server before calling `load_local`. A page message is never proof
of caller identity.

## Hivemind

Run `HIVE_SDK=/path/to/Hivemind/sdk make hivemind` with the graph-enabled
development SDK. The pinned default compiler cannot read `.hvb`. The
[Ny host](../code/tests/hivemind/main.ny) owns three sample warrant
verdicts and a 64-bit count. A typed graph function receives just the count
and a boolean. It counts one refusal eligible for review. Only a trusted
decision maker can actually approve it.

The binary graph source can be regenerated from
[author.py](../code/tests/hivemind/author.py) using the matching SDK's
`hive.zip`. No Python runtime is needed for the test. Consumers tracking
live probes should retain source, function, node ID and generation together.
A regenerated graph may renumber nodes. The fixture tests the typed call
only. Hot reload and migration belong to the graph host.

## OS and compatibility runtimes

[The Ny vessel](adr/0003-vessel-links.md) checks a single supervised
image and host-provisioned loopback. A2E separately verifies experimental
signed A2E1 packages and their runtime identities on Linux. A successful
compatibility launch does not confer Anomalous kernel grants. The host
must resolve the image, actor, allowed services and lifetime independently.
The kit has no API for trusting a suffix, claiming a signer or choosing
a loader through an application declaration.
