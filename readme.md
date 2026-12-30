<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Anomalous Dimension

Dimension is the application development kit for
[Anomalous](https://github.com/exec-software/exec-anomalous). Ny, Matrix and
C developers can use named operations and interpret permission decisions
without hard-coding kernel operation numbers or binary layouts. Each
**dimension** groups related interfaces, a manifest and a guide. The
manifest distinguishes tested operations from specifications.

**Status · v1-rc.1 · pre-alpha OS.** The local examples run on Linux.
Seven kernel operations have been exercised in the x86-64 Ny vessel
(supervised service) under QEMU. The Darwin C11 consumer exercises three
calls with a static archive, one dynamic library and two dynamic
libraries that initialize in dependency order. One disk also runs two
separately supplied Darwin programs at different addresses. The second
program relies on the loader to discover an indirect dependency.
These tests cover specific programs. There is no general application
installer or production host.

[Support Execute Software on Ko-fi](https://ko-fi.com/execsoftware)

## Build your first program

Use an x86-64 Linux [NIL Framework](https://github.com/exec-software/exec-nilf)
SDK containing `nilcompiler`, `nilinterpreter`, `nilassembler`, `nilbuild` and
`nilstd`. An Anomalous checkout with a populated `runtime/` also supplies this
SDK. The kit was tested with the clean SDK built at NIL Framework
revision `167ae3a`. With Bash 5, GNU coreutils and jq, run these commands
from the kit root.

```sh
export NIL_SDK=/path/to/sdk
./dimension list
mkdir -p build
./dimension build code/examples/hello.matrix build/hello.nil anomalous.warrant
"$NIL_SDK/nilinterpreter" --no-ai build/hello.nil
```

The [example](code/examples/hello.matrix) asks whether an unattended
agent should take an action visible to others. It prints
`Queue the outward action for review.` No kernel or network is involved.

To install a private copy of the SDK in this checkout, run
`./setup.sh --offline` with `NIL_SDK` set. Setup checks the catalog and
builds the bundled Execute project tool. Subsequent kit commands can run
with `NIL_SDK` unset. The installed interpreter is
`.execute/toolchain/nil-sdk/bin/nilinterpreter`. The equivalent explicit setup
command is `./setup.sh --no-clone --project-type nil-module`. Run
`.execute/toolchain/execute/scripts/execute.sh --help` to see the Execute
commands.

Without an SDK, `./setup.sh` can fetch `exec-software/exec-nilf` and its
pinned source units into `.execute/runtime/exec-nilf`. Run the build
command printed by setup, then rerun `./setup.sh --offline`. Existing
`.execute/runtime/exec-nil-framework` checkouts still work. Setup leaves
both layouts in place. See [ADR 0015](docs/adr/0015-nil-source-units.md)
for the source layout, SDK selection and compatibility checks.

## Try a permission check

An unattended agent can rearrange a window, but starting a program requires
approval. An application can check this rule before offering to queue a launch.

With the [NIL SDK](https://github.com/exec-software/exec-nilf)
installed, set `NIL_SDK` to the directory containing `nilcompiler` and
`nilinterpreter`. From the repository root, create `build/` with
`mkdir -p build` and save this example as `build/example.ny`.

```ny
module warrant_demo
import anomalous.warrant

fn main() -> i32
    println(link_name(link_connect))
    if not unattended_may(consequence_execute) then
        println("Wait for approval")
    end if
    return 0
end fn
```

Compile the example with the [warrant module](code/anomalous.warrant/open.ny)
and run it locally. No Anomalous guest is required.

```sh
"$NIL_SDK/nilcompiler" --no-bundle -o build/example.nil \
    code/anomalous.warrant/open.ny build/example.ny
"$NIL_SDK/nilinterpreter" --no-ai --strict-bounds build/example.nil
```

```text
connect
Wait for approval
```

The result is a prediction. Only the host can grant permission. If the host
refuses a request, display the verdict’s `because` field and offer its `remedy`
when `is_grantable` returns true.

## Build the interfaces

To compile the rite and warrant modules as NIL libraries, run this from the
repository root.

```sh
mkdir -p build
for name in rite warrant; do
    "$NIL_SDK/nilcompiler" --emit-library --emit-binary-nil --no-bundle \
        -o "build/$name.nillib" "code/anomalous.$name/open.ny"
done
```

The [rite declarations](code/anomalous.rite/open.ny) depend on host bindings.
The [rite manifest](code/anomalous.rite/dimension.nildata) records seven
operations exercised by the [QEMU fixture](docs/adr/0003-vessel-links.md),
including `port_declare`, `endpoint_send` and `endpoint_receive`. The
[warrant manifest](code/anomalous.warrant/dimension.nildata) records the
limits of local checks. See [Choose a dimension](#choose-a-dimension) for
Matrix and C support and the other modules.

## Build a package for Reactor

An application can offer several independent modules. In the
[Studio declaration](code/examples/studio.nildata), a person can place the
editor and preview together, place the editor alone, or find an export verb
with no card. A second [package](code/examples/tools.nildata) has no view at
all. These hosted previews use the Lambda package model. The guest ABI,
normal launch and system-wide settings service remain in development.

```sh
./dimension reactor code/examples/studio.nildata
./dimension palette code/examples/studio.nildata proofread
./dimension build code/examples/tools.ny build/tools.nil anomalous.application
"$NIL_SDK/nilinterpreter" --no-ai build/tools.nil -- "one two three"
```

The palette finds `place.example.studio.preview`. The [Reactor host API](code/anomalous.reactor/readme.md)
checks the current desk before it places cards. The optional Lambda
adapter can add a whole view while keeping the desk's existing cards.
The [native guest check](docs/integrations.md#native-uniscreen-controls)
covers search and shortcuts for built-in instruments.

The last command prints `3`. See the [application guide](code/anomalous.application/readme.md)
for typed inputs, context, capabilities and the optional Lambda checks.
The [Matrix example](code/examples/settings.matrix) keeps settings in
memory. A trusted Linux host can also opt into
[durable settings](code/anomalous.settings/readme.md). For native workers
and shared stores, use `open_portable_settings` and run `make portable-settings`.

## Keep applications available across restarts

Use the [inventory API](code/anomalous.inventory/readme.md) inside a trusted
Linux host. Review a complete set of builds, publish the change and recheck
the objects before restoring a menu. Updating a build retires old menus
and inventory-bound approvals, even when the public version stays the same.

```sh
make inventory
./dimension stage build/inventory-include anomalous.inventory
```

After the host closes an existing inventory, use
`./dimension inventory DIRECTORY SCOPE_ID` to list its saved references.
Inspection never launches a program or grants an action.

## Authorize a hosted action

A trusted host can approve **one use of one verb** for a principal, session,
placement and target generation. See the [Fission example](code/examples/fission.ny)
for separate rules for guest status, start, pause, resume and shutdown.
The example reads a declaration and exercises decisions without starting a VM.
The optional [live checks](docs/integrations.md#live-fission-guests) boot
two disposable guests and verify that an approval cannot follow a replaced guest.

```sh
make admission
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission
```

The [host API](code/anomalous.admission/readme.md) spends the approval on
the first attempt, including a refused attempt. Linux A2E can separately
[compare Fission transitions and warrant checks](docs/integrations.md#fission-and-a2e).
The kernel can also withdraw a right on a running supervised channel.
There is no automatic connection between these hosts and kernel grants.

For [Storage Cleanup](code/anomalous.cleanup/readme.md), a person or
Atoma can request a local estimate. Applying the reviewed preview needs
separate approval and a person present. Run `make cleanup` to exercise
both decisions without touching storage.

For [Covenant](code/anomalous.covenant/readme.md), authorize a local
package check separately from an update or rollback. Each change needs
the reviewed plan digest, the live environment generation and a person
present. Run `make covenant` to check the decisions without changing an
installation.

The [desk command catalogue](code/anomalous.desk/readme.md#commands-and-shortcuts)
lets a shell search action titles and keywords, show disabled commands
and validate shortcut changes together. Resolve the enabled ID on the
current desk and check authorization again before dispatch.

Atoma is the default agent on Anomalous. See the [Atoma integration
guide](docs/integrations.md#atoma) for readiness, platform authorization
and the current limits of native execution.

## Connect two cards

```sh
make wiring
LAMBDA_ROOT=/path/to/exec-lambda DIMENSION_CONSUMERS=1 ./code/tests/wiring.sh
```

A host can approve a Studio draft for Preview, or the CPU card's usage
reading for Signal's Peak card. A saved layout cannot authorize either
transfer. [The wiring API](code/anomalous.wiring/readme.md) checks the
live connection and both endpoint sessions again before releasing a value.
[The Oculus test](docs/integrations.md#headless-oculus-wiring) drives
the real desk controls without opening a display.

## Share one property with an assistant

```sh
./dimension reactor code/examples/studio.nildata theme
make properties
```

Reactor finds the editor's public theme declaration. The Linux check
runs a Ny host, a writer and a read-only assistant in separate processes.
It checks sender credentials, a disconnected writer's queued edit, expiry
and reopening a saved value with fresh authorization. See the
[properties guide](code/anomalous.properties/readme.md) for the API,
test policy and host responsibilities. This check uses Python 3 on Linux.

## Restore a desk in an external project

[Workbench](code/examples/workbench.ny) joins a checked Studio declaration,
the desk API and a persistent preference. Each launch creates a new desk.
The shell remembers the view by package and profile. Try the following
commands in Bash with `NIL_SDK` set to an absolute SDK directory.
The helper requests a separate `.nil` file on drivers that bundle by default.

```bash
mkdir -p build
project=$(mktemp -d "$PWD/build/workbench.XXXXXXXX")
mkdir -p "$project/code/examples"
cp code/examples/workbench.ny code/examples/studio.nildata "$project/code/examples/"
cp code/examples/nil.project.nildata "$project/"
./dimension stage "$project/dimensions" anomalous.application anomalous.desk anomalous.settings
(
    source code/kit/nilbuild.sh
    dimension_nilbuild_options "$NIL_SDK"
    cd "$project"
    "$NIL_SDK/nilbuild" build --project nil.project.nildata --sdk "$NIL_SDK" "${nilbuild_flags[@]}"
    mkdir -m 700 state
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- create "$PWD/state" default
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- select "$PWD/state" a2e focus
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- show "$PWD/state" default
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- show "$PWD/state" a2e
)
```

The last two processes report `edit` for `default` and `focus` for `a2e`.
These names represent sample contexts. The example runs entirely on the
Linux host. It never starts a compatibility runtime. An unknown or removed
view is refused without replacing the saved preference.

`stage` checks the selected exports and creates a **new** include directory
with regular Ny sources, manifests, license and notice. It refuses an existing
destination. The [project](code/examples/nil.project.nildata) sets `includePaths`
to `dimensions` so `nilbuild` resolves `anomalous.desk` as `anomalous/desk.ny`.
The [integration guide](docs/integrations.md) covers Djinn and the optional
desktop and language checks.

## Choose a dimension

| Dimension | What you can use | Where it runs |
| --- | --- | --- |
| [anomalous.admission](code/anomalous.admission/readme.md) | Check, consume or revoke a scoped approval | Ny and Matrix · trusted host |
| [anomalous.application](code/anomalous.application/readme.md) | Validate packages, find modules, select layouts, check arguments and plan verbs | Ny and Matrix · hosted preview |
| [anomalous.cleanup](code/anomalous.cleanup/readme.md) | Approve a storage preview or one attended cleanup | Ny · trusted host |
| [anomalous.covenant](code/anomalous.covenant/readme.md) | Authorize a local package check or one reviewed update or rollback | Ny and Matrix · trusted host |
| [anomalous.desk](code/anomalous.desk/readme.md) | Inspect shapes and ports, select, reorder or close desks, search commands and remap shortcuts | Ny and Matrix · hosted preview |
| [anomalous.inventory](code/anomalous.inventory/readme.md) | Remember installed builds and bind menus and approvals to verified editions | Ny · trusted Linux host |
| [anomalous.properties](code/anomalous.properties/readme.md) | Bind one declared property to a revocable person or agent session | Ny · trusted host |
| [anomalous.reactor](code/anomalous.reactor/readme.md) | Find installed cards and resolve a layout for the active desk | Ny · trusted host |
| [anomalous.settings](code/anomalous.settings/readme.md) | Share typed, versioned preferences within an explicit scope | Ny and Matrix · trusted Linux host, memory or disk |
| [anomalous.wiring](code/anomalous.wiring/readme.md) | Approve, deliver and revoke text or usage readings between live cards | Ny · trusted host |
| [anomalous.warrant](code/anomalous.warrant/readme.md) | Name links and consequences, preview policy, read a verdict | Ny, Matrix, C11 · local |
| [anomalous.document](code/anomalous.document/readme.md) | Validate bounded text and match a save reply while editing continues | Ny, Matrix · local |
| [anomalous.rite](code/anomalous.rite/readme.md) | Write text, read session input, yield, fill a rectangle, declare a port, send and receive | Ny and Matrix · native vessel host. C11 · checked callback adapter |

The optional [anomalous.html](code/anomalous.html/readme.md) source preview
can open explicit HTTP and HTTPS addresses through `load_web`. It
requires a separate Linux host SDK, WebView provider and web sources.
Its dependencies are outside the pinned catalog. Inspect the contract with
`./dimension show anomalous.html`. To build a browser card, follow the
[host setup](code/anomalous.html/readme.md#build-and-verify) and request
`anomalous.html anomalous.application` explicitly in `build` or `stage`.
For persistent website data, request
[anomalous.html.profile](code/anomalous.html.profile/readme.md). It includes
the base HTML module and needs a profile-capable SDK and provider.

For the x86-64 guest, the [Darwin C declarations](code/interop/darwin/readme.md)
cover `write`, `__error` and `_exit`. The kit's C11 consumer sees −1 and
errno 9 after an invalid write, writes ten bytes to stdout with errno
still 9 and exits with status zero. Run `make darwin` to check the object
without a vendor SDK. [Boot the same consumer](code/interop/darwin/readme.md#boot-the-c-consumer)
with `make darwin-guest` for a static link, `make darwin-dynamic-guest`
for one dynamic library or `make darwin-startup-guest` for two libraries
with a rebased pointer and ordered initializers. Run
[`make darwin-discovery-guest`](code/interop/darwin/readme.md#two-external-programs-on-one-disk)
to boot both the original consumer and a second program that imports
only `write` and `_exit`.

Ny and Matrix import the same public module. The [C example](code/examples/hello.c)
uses a local console callback and needs only a C11 compiler.

```sh
mkdir -p build
cc -std=c11 -Wall -Wextra -Werror -Icode code/examples/hello.c -o build/hello
./build/hello
```

## Check what exists before depending on it

```sh
./dimension show anomalous.rite
./dimension reach anomalous.rite endpoint_send
./dimension reach anomalous.rite input_read
./dimension json anomalous.document
./dimension check
```

The two reach queries print `proven` and `specified` respectively.
**Proven** describes the documented test environment. **Specified** identifies
a contract whose operation the kit cannot perform. A manifest also lists
limitations under `reach.open`. None of these claims grants permission.
The kernel decides which calls an admitted vessel may make.

`reach` exits 0 for either known classification, 1 for `unknown` or an error.
Check the returned word when selecting a feature. `json` emits the validated
manifest for tooling. `check` compares each version pin and public function
with compiler reflection. `build` accepts a Ny or Matrix entry point, an
output path and one or more dimension names. Choose a `.nil` file for a
hosted program. Include `--reflect` before the names to add the runtime
manifest reader, or use that switch alone for a metadata tool.

For a freestanding x86-64 vessel object, choose a `.o` file.
Hosted dimensions require `.nil` output. The following
builds the same Matrix probe used in the native link checks.

```sh
./dimension build code/tests/languages/rite.matrix build/probe.o anomalous.rite
```

The object still requires the native runtime, a vessel entry point and host
admission. The hosted reader relies on the standard library, so `--reflect`
is available only for `.nil` output.

## Verification and support

- [Build, test and package the kit](contributing.md)
- [Manifest contract and runtime reflection](code/readme.md)
- [Design and qualification evidence](docs/adr/0001-verify-dimension-reach.md)
- [Guest permission checks](docs/adr/0003-vessel-links.md) · [Settings recovery](docs/adr/0004-hosted-settings.md)

## Project information

[Contributing](contributing.md) · [Report a security issue](security.md) · [Contributors](contributors.md) · [MIT license](license) · [Notices](notice.md)

## Source package

[Package Dimension with Djinn](docs/djinn.md).
