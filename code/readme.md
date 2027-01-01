<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Dimension contracts

The [catalog](kit/catalog) selects one exact rolling version per dimension
for this kit. Each line contains a module name and a version separated by
one space. An optional third field, `hosted`, requires the NIL host
runtime and prevents freestanding object builds.
The CLI checks, stages and builds `anomalous.admission` with the
catalogued editions of `anomalous.application` and `anomalous.warrant`.
`anomalous.properties` adds settings and admission. `anomalous.wiring`
adds desk and admission. `anomalous.cleanup`, `anomalous.covenant`,
[`anomalous.hardware`](anomalous.hardware/readme.md) and `anomalous.network`
each use admission. Staging includes admission's dependencies in all six cases.
`anomalous.reactor` uses application and desk. Staging `anomalous.inventory`
brings in Reactor and admission with their dependencies, six modules in
all. The compiler resolves these checked sources ahead of project imports.

The [hosted editor](anomalous.editor/readme.md) uses the NIL standard
library directly. Staging `anomalous.editor` supplies the same Ny source
to Ny and Matrix consumers. The host must authorize the directory and
file before use. The original clean NIL `167ae3a` SDK can list and inspect
the manifest. On that SDK, `check` reports that it skips editor reflection,
and `stage` and `build` refuse the editor because verified rooted I/O is
unavailable. See [ADR 0093](../docs/adr/0093-hosted-editor-documents.md).

[Atom presentation](anomalous.presentation/readme.md) stages independently.
It needs only the hosted NIL standard library. Run `./dimension presentation`
to check the [example](examples/presentation.ny) without a display.

When the compiler advertises `--reflection-primary`, the CLI requests
it for hosted analysis. The primary scope and every declaration's
source path must match the requested unit. NIL still checks imports.
Older SDKs report all units together. The CLI filters that report by
source path and retries truncation with identical sources and standard
library under a short private path. Both paths require successful,
semantically checked and complete reflection. A failed primary report
cannot trigger the legacy fallback.

The [Tutor module](anomalous.tutor/readme.md) uses standard NIL types
and the host's semantic action registry. Stage `anomalous.tutor` for
either Ny or Matrix. The registry, input source and presentation stay
with the host. See [ADR 0096](../docs/adr/0096-hosted-tutor-guides.md).

The catalog controls `list` and `check`. Name the optional
[HTML module](anomalous.html/readme.md) explicitly to inspect, build or
stage it for a compatible Linux host. Its optional
[profile extension](anomalous.html.profile/readme.md) also stages the base
module.

The [folder picker](anomalous.folder/readme.md) is an optional shared
source for Ny and Matrix. Inspect `anomalous.folder` with `show`, `json`
or `reach` even on an older SDK. Explicit `build` and `stage` requests
check the public UI declaration before hosted compiler analysis.
[ADR 0098](../docs/adr/0098-window-folder-picker.md) describes the
window and permission boundaries.

The source archive also includes the [Darwin C header](interop/darwin/readme.md)
for the x86-64 consumers. The [static](interop/darwin/reach.nildata),
[one-library](interop/darwin/dynamic-reach.nildata),
[two-library](interop/darwin/startup-reach.nildata),
[discovery](interop/darwin/discovery-reach.nildata),
[main](interop/darwin/main-reach.nildata),
[three-write](interop/darwin/writes-reach.nildata) and
[process](interop/darwin/process-reach.nildata) records cover only
that C interface. The CLI does not stage it as a Ny module.
Other unlisted directories are excluded.

Each selected directory ships `dimension.nildata`, `open.ny` and `readme.md`.
Matrix imports the same module using `read everything from anomalous.warrant`,
for example. C interop requires `open.h`. The kit builds in the ignored
`build/` directory. The project toolchain lives under `.execute/`.

The dimension manifest describes the kit API. An [application declaration](anomalous.application/readme.md)
separately describes a package that a host can discover and arrange.
Use `./dimension reactor PACKAGE.nildata` to inspect that declaration.
Use `./dimension palette PACKAGE.nildata [SEARCH]` to preview the
[placement commands](anomalous.reactor/readme.md) an empty desk would offer.

The [permission hub](anomalous.permissions/readme.md) uses the NIL
standard library. Stage `anomalous.permissions` for Ny or Matrix to
inspect host-provided requests and grants. The review and revocation
links carry no authority. See [ADR 0097](../docs/adr/0097-permissions-hub.md).

## Manifest v1

[The document manifest](anomalous.document/dimension.nildata) is a complete
example. Use NILData 1. The kit accepts up to 64 KiB per manifest and
256 unique, single-line text entries per array.

| Field | Contract |
| --- | --- |
| `schema` | `anomalous.dimension.v1` |
| `name` | `anomalous.` followed by a lowercase identifier, or the registered extension `anomalous.html.profile`, matching its directory |
| `title` | Nonblank, single-line text |
| `version` | Exact `vN` or `vN-rc.M`, with positive whole numbers |
| `opens` | One or more named subsystems |
| `languages` | Consumers supported by this source module, `ny` or `matrix` or both |
| `interop` | Empty, `c`, or both `c` and `c++` for a shared C ABI header |
| `reach.proven` | Public functions exercised in the documented environment |
| `reach.specified` | Names of operations or decisions without a callable implementation here |
| `reach.comment` | Optional summary of the evidence and its scope |
| `reach.open` | Optional array of limitations, each stated as a complete observation |

The two reach lists are required and disjoint. Names use ASCII lowercase
letters, digits and underscores and begin with a letter. Unknown fields
are rejected. Keep comments on the reach object. NILData arrays accept
only `item is …` entries.

## Runtime reflection in Ny

Compile [the reader](kit/manifest.ny) alongside your application with the
NIL standard library. Pass manifest text and the expected module name to
`open_dimension`. The caller chooses the source and checks the version
against its own pin. The CLI does both using the kit catalog.

Build the [reflection example](examples/reflect.ny) from the kit root.

```sh
mkdir -p build
./dimension build code/examples/reflect.ny build/reflect.nil --reflect
"$NIL_SDK/nilinterpreter" --no-ai build/reflect.nil
```

`describe()` returns a checked NILData snapshot. `reflect(name)` returns
`proven`, `specified`, `unknown` or `closed`. Closing twice is harmless.
Aliases see the same close, while independent opens stay valid. Treat
handle fields as internal. Previously copied metadata remains ordinary data.

This handle controls access to the snapshot. Statically compiled functions
have their own lifetime. The [C rite adapter](anomalous.rite/open.h)
also checks each call against a live host binding. Closing either kind
of handle has no effect on kernel rights.
