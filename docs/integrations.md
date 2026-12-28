<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Building against other Anomalous projects

Use the [external workbench](../readme.md#restore-a-desk-in-an-external-project)
to exercise application discovery, desk selection and durable preferences
together. The compatibility checks below use separate runtimes. None
changes the installed SDK or grants an application permission to run.

## Execute and Djinn

Use the [Djinn package guide](djinn.md) to inspect, check and package the
Dimension source checkout. For a self-contained kit with the setup script
and Execute tool sources, use `make verify-package` in a Git checkout.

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

## Atoma

Anomalous selects Atoma as its default agent. The independently versioned
`exec-anomalous-vessels-atoma` package mounts at `vessels/atoma` in the OS
checkout. It supplies the native default identity and readiness used by
the guest presentation. The installed name stays visible while the
agent is offline, and ordinary desk controls remain usable.

Applications should declare typed operations with discoverable effects.
Use the same host-controlled preview and authorization path when a
person or an agent asks to run an operation. The platform broker must
resolve the current principal, attendance and grants from the live
session, then recheck them before dispatch. It must attribute decisions
and outcomes in the audit trail, honor revocation and cancel work when
the authorized request is withdrawn.

Treat model text and requests from a paired phone or Atoma Host as
inputs to the conversation. A pairing or chat identity grants no native
warrant. For the existing hosted patterns, see the [warrant
guide](../code/anomalous.warrant/readme.md) and [admission
guide](../code/anomalous.admission/readme.md).

Current validation covers native default selection and offline guest
presentation. Authenticated native operations and their transport
remain specified. The kit defines no Atoma client API, host binding or
transport. See [the decision record](adr/0008-atoma-default-agent.md).

## Covenant package management

Check the [Covenant approval contract](../code/anomalous.covenant/readme.md)
against a provider checkout. The host reads its declaration without
running provider code or switching generations.

```sh
export COVENANT_ROOT=/path/to/exec-anomalous-vessels-covenant
./dimension reactor "$COVENANT_ROOT/code/covenant.nildata" packages
make covenant
```

An approved check reads local state. A separate, attended approval covers
one update or rollback. Resolve the live plan under the provider lock
before use. The provider owns package verification and activation.

## Storage Cleanup

Run the hosted checks against the [cleanup service](https://github.com/exec-software/exec-anomalous-vessels-cleanup).
The kit reads the service declaration and compiles the test client from
its own sources. The check never invokes storage operations.

```sh
export CLEANUP_ROOT=/path/to/exec-anomalous-vessels-cleanup
./dimension reactor "$CLEANUP_ROOT/code/cleanup.nildata" storage
make cleanup
```

See [the host sequence](../code/anomalous.cleanup/readme.md) for the
approval boundary and the provider's responsibilities.

## Lambda, desk and profiles

- `make lambda` checks the projected manifest and Reactor search against
  Lambda's own sources. The interpreter at `167ae3a` passed. Native
  compilation of the same bridge requires record arrays. With Lambda at
  `4d53730`, Linux host SDKs `d4441ae` and `dfd0800` both matched the VM.
  Set `DIMENSION_LAMBDA_NATIVE=1` and `NIL_SDK` for the native comparison.
- `make consumers` additionally reads Monitor, Signal and Antimatter Next from
  their own checkouts. It checks the CPU and memory cards, metric access
  requests, three Next layouts, conversation ports and the headless
  interface preference. It refuses an undeclared send action. Only package
  data crosses this boundary. These checks neither run the worker nor
  start a chat. The [wire example](../code/examples/monitor_wire.ny)
  supplies synthetic readings and host approvals. It checks the two
  Lambda v1 descriptors as unescaped ASCII files of at most 8192 bytes.
  Set `DIMENSION_WIRING_NATIVE=1` with a compatible host SDK to compare
  native and interpreted wire delivery.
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

## Reactor placement

```sh
export LAMBDA_ROOT=/path/to/exec-lambda
export FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission
export ANOMALOUS_ROOT=/path/to/exec-anomalous
./dimension palette "$FISSION_ROOT/code/fission.nildata"
make reactor fission-placement
# With a compatible Linux LLVM SDK in NIL_SDK
DIMENSION_REACTOR_NATIVE=1 make reactor fission-placement oculus-reactor
```

For Photon, set `PHOTON_ROOT` to its checkout and `LAMBDA_ROOT` to Lambda.
Run `make photon-placement` to read the package declaration and check
both the shipped stack and the placement of `org.anomalous.photon.page`
on a personal field. The check exercises Lambda's actual layout code
without launching a browser. Use `DIMENSION_REACTOR_NATIVE=1` for the
native comparison. The check also moves a tab, verifies that the old menu
is stale and confirms that a same-position drop preserves a fresh menu.
See [ADR 0012](adr/0012-desk-removal-and-free-placement.md) and
[ADR 0018](adr/0018-desk-reordering.md).

The [Reactor API](../code/anomalous.reactor/readme.md) exposes Fission's
status and lifecycle cards. Its headless host stays out of the placement
list. The Lambda adapter appends both cards to an existing Studio desk
or leaves the page and names unchanged. No VM is started by this check.

The Oculus check exports Anomalous `519a097` and Lambda `0285106` from
local Git history. Override `OCULUS_REVISION` and `LAMBDA_REVISION` to
test another pair. It compares the IDs, order and availability of six
commands, creates a profile and places Monitor on Signal's desk. Undo
and redo must each cover the entire change. The test runs in memory
with a temporary home and no connection to the running desktop.

## Installed applications

```sh
make inventory
FISSION_PREFIX=/path/to/packaged/fission make fission-inventory
ANOMALOUS_ROOT=/path/to/exec-anomalous make program-inventory
# Optional native comparison with a matched Linux LLVM SDK in NIL_SDK
FISSION_PREFIX=/path/to/packaged/fission DIMENSION_INVENTORY_NATIVE=1 make inventory fission-inventory
ANOMALOUS_ROOT=/path/to/exec-anomalous DIMENSION_INVENTORY_NATIVE=1 make program-inventory
```

The [host API](../code/anomalous.inventory/readme.md) persists a scoped
set of object references. The [Fission example](../code/examples/fission_inventory.ny)
uses a trusted Linux package with `lib/fission` under its prefix. The
test copies 15 specified regular files to private storage, measures their
relative names and bytes, and checks a relocation and a change to
`machine.py` alone. It resolves four commands and a two-card view, then
simulates an attended status read and checks replay and revocation.
This test never runs the supplied Fission code. Measure all inputs to a
real launch under the provider's own policy.

The Anomalous check archives revision `18bd5294917f679be1d54a33a4f8db0e14178bd0`
by default. Set `ANOMALOUS_REVISION` to select a different compatible
commit. It needs the OS toolchain, cached Cargo dependencies and `jq`.
The OS inspector refuses the unsigned console fixture under an empty
service ceiling. With `console_write` it supplies an image measurement and
a service decision. A fixed host mapping checks that requirement against
a headless declaration before activation and on restart. The image digest
alone cannot approve publication. The example contributes no placement
commands and the inspector reports no execution.

## Native Uniscreen controls

```sh
ANOMALOUS_ROOT=/path/to/exec-anomalous make uniscreen
```

Use a checkout containing the full-word search fix from Anomalous
`4421df1` or its equivalent. The test uses the checkout's committed
`HEAD` unless you set `ANOMALOUS_REVISION`. At `18bd529`, the prefix
`react` worked but the full query `reactor` faulted on its seventh
character and returned to the bootstrap shell. The test keeps the
full query as a regression check.

The test exports the OS to a private build directory and uses the
checkout's pinned runtime for the guest. The host SDK reads the same
desk actions as the guest build.
It finds Reactor by title, predicts the shortcut conflict with Settings
and supplies a valid replacement key.

The test boots a disposable QEMU image with networking and the display
window disabled. It compares the menu pixels after direct invocation,
search, remapping and session restart. The shell must report resource
release and the first frame must return unchanged. The native guest
offers built-in instruments. Installed third-party cards still use the
hosted path above.

## Headless Oculus wiring

`make oculus-wiring` exports trusted Git revisions of the two projects,
compiles the Oculus desk with Lambda's host code, and drives permission
and cable controls in memory. Both revisions default to their respective
`HEAD`. This requires the newer Linux host SDK. The pinned kit compiler
can run `make wiring` and the declaration example independently.

```sh
export ANOMALOUS_ROOT=/path/to/exec-anomalous LAMBDA_ROOT=/path/to/exec-lambda
export NIL_SDK=/path/to/compatible/linux/sdk
OCULUS_REVISION=c0e6304 LAMBDA_REVISION=ffa31a5 DIMENSION_WIRING_NATIVE=1 make oculus-wiring
```

This combination passed with NIL development build `b4003ee`. Use local
clones containing those commits or select compatible revisions. Build
fresh NIL files with a matching compiler, VM and native tools. Some older
binary NIL editions lack the typed array metadata the newer VM requires.

The fixture compares independent Lambda and Dimension deliveries of a
synthetic 614-permille reading. It parks the connection by withdrawing
Monitor access, then exercises deletion on a fresh desk. Both paths
withhold a pending sample. The comparison uses the real desk code and
synthetic sessions. It neither installs a provider nor changes the running
desktop. Hosts must call the API themselves at their delivery boundary.

## Private preferences on a Linux host

Use [`open_portable_settings`](../code/anomalous.settings/readme.md#keep-settings-across-restarts)
for Fission machine defaults and other preferences shared with a native
host. Integer, boolean and NUL-free text settings use the same bytes under
both runtimes. A binding still requires an independent host decision.

```sh
make portable-settings properties
# With a matched Linux LLVM SDK in NIL_SDK
DIMENSION_SETTINGS_NATIVE=1 DIMENSION_PROPERTIES_NATIVE=1 make portable-settings properties
```

The cross-runtime check updates a machine memory value from 512 to 1024
and reopens it from the other runtime. It also checks version conflicts,
the 256-byte boundary and refusal of a legacy value containing NUL.
The native property check runs the same editor and assistant processes
through a compiled host, including restart and reauthorization.

`make properties` checks a real editor process and a read-only assistant
against [a Ny preferences host](../code/examples/property_host.ny).
The supervisor checks Linux credentials and selects the corresponding
authority for each request. A single-property binding also serves a
trusted host that stores an opaque pointer. For example, Oculus can use
`bind_setting(store, scope, "private", "layout", "read_write")` for its
two-slot layout pointer. Before publishing a spare it can call
`settings_current(session)` and verify the selected companion object.
A successful versioned write commits the new pointer. These calls do
not make the two objects an atomic filesystem transaction.

## Native Linux presentation

The optional [HTML preview](../code/anomalous.html/readme.md) ships as
source. It needs the mount-capable host SDK, external web sources and a
trusted WebKitGTK provider. The tested combination was Oculus host
`d4441ae`, web `082af3a` and WebView `90f953f`. The VM and native client
both passed `make html-https` on an isolated Linux display. Stage
`anomalous.html` alongside `anomalous.application` for a browser card.
Supply both web source directories separately to the project. Photon can call
`load_web(view, address)` after `Ready`. The [navigation contract](adr/0010-explicit-web-navigation.md)
leaves redirect and link approval with the host. The offline fixture
checks HTTP and HTTPS success, refusal of an untrusted certificate and
separate events in two mounted views. [ADR 0011](adr/0011-hosted-html-consumers.md)
describes the private trust setup. No provider binaries are distributed. A host must verify the
private server before calling `load_local`. A page message is never proof
of caller identity.

For a persistent Photon view, explicitly stage
[anomalous.html.profile](../code/anomalous.html.profile/readme.md). The
host supplies a private directory and imports both the base and profile
modules. `mount_profile_html` returns the standard pending HTML control.
Keep the temporary mount path for older SDKs. See
[ADR 0019](adr/0019-optional-website-profiles.md) for the lifetime and
verification requirements.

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

## Fission and A2E

`make fission` checks the exported `org.anomalous.fission` declaration.
The public summary is separate from `fission.vm.status.read`. Start,
pause, resume and shutdown each require the corresponding `fission.vm.*`
right. The [host example](../code/examples/fission.ny) uses sample approvals
and a simulated paused state. Its control checks never start a provider.

For the compatibility comparison use trusted local source trees on x86-64
Linux with Python 3, cryptography, GNU build tools, liblz4 and the pinned
Linux NIL SDK. This target compiles Fission's Ny module and runs source
from the A2E checkout. Set the paths explicitly if the projects are not
siblings of this kit.

```sh
export FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission
export A2E_ROOT=/path/to/exec-anomalous-linux-a2eruntime
make fission a2e
```

`make a2e` checks the same binary NIL edition on the Linux interpreter and
the experimental A2E ANPG runtime. It signs a disposable test envelope in
memory, uses both roles of the existing Antimatter profile and requires
only `edition_read`. The direct `main` call initializes warrant constants.
The test verifies the program digest, signed envelope identity, return
value and output. No account, installed key, display or running guest is used.

The test checks the public package inspection result, role digests,
signing identity and read-only grant, then requires refusal of an unapproved
Linux probe. The guest checks Fission's state predictions, unattended
action policy and two desks sharing one title. After switching desks, the
display must carry the new generation, layer and drawer placement without
carrying forward the previous desk's guest action. Both roles distinguish
a saved usage wire from a connected one, keep the snapshots independent
and reject absent or mistyped endpoints. Both also check shortcut dispatch
for enabled, disabled and reserved combinations. A mixed-case search
must find a disabled card without enabling it. Remapping a shortcut
must keep the source rows unchanged and reject conflicting assignments.
Use an A2E runtime with Boolean array append and character comparison
support. Older development snapshots stopped in `bind_commands` or
`search_commands` before completing those checks.

This check exercises metadata and command selection only. It
does not run the full host approval service, deliver a live value or
admit Fission as a standalone A2E application. That path still requires
support for the emitted NIL version, file access, regular expressions and
class updates. An unsupported instruction is a runtime failure. Only a
completed policy evaluation can report a permission refusal.

## Live Fission guests

The optional live checks use the project's trusted Linux development
launcher, QEMU TCG, GNU `as` and `ld`, and the Linux NIL SDK. They copy the
launcher and sources to a private directory. No active desktop, existing VM
session or installed guest disk is used.

```sh
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission-live
# For a native OS boot, first run make image in the Anomalous OS checkout.
export ANOMALOUS_IMAGE=/path/to/exec-anomalous/build/anomalous.img
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission-anomalous
```

The first command builds the disposable BIOS fixture. The second copies a
trusted 16 MiB raw Anomalous build artifact and waits for `boot.ready` on
the serial channel in each VM. The image path is a test operator input.
Neither the application nor a guest passes a media path to the host.

The [Ny controller](../code/tests/fission_live.ny) simulates separate
person and assistant sessions, independent approvals and a logical clock.
The [test driver](../code/tests/fission_live.py) gives the host a fresh
opaque generation before each launch and observes real state through
Fission. The [session API](../code/anomalous.admission/readme.md#bind-a-session-and-check-a-receipt)
keeps a single pending approval per binding. Each recorded decision is
checked without placing guest state in the receipt. The driver accepts
exactly ten actions across two guests, checking each
response before continuing. Seven refused attempts must emit no command.
They cover cancellation, the wrong principal, an incompatible operation,
replay, lost attendance, expiry and an unused shutdown approval for the
previous generation of the same guest slot. Both guests must exit and
leave the original image unchanged and their scratch directory empty.

This private pipe is test infrastructure. A production provider must own
the authenticated session, policy, media and guest lifetime, and serialize
the final check with dispatch. The example does not authenticate a person
or assistant or turn the Linux provider into a kernel service.
