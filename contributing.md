<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Contributing to Anomalous Dimension

Read [`seed.md`](seed.md) first. It records what is built, what is unfinished,
and why — most proposed changes turn out to be an argument with something
recorded there, which is a fine thing to argue with, as long as the argument is
explicit.

## Local workflow

1. Set `NIL_SDK` to a complete NIL SDK or install a local copy with
   `NIL_SDK=/path/to/sdk ./setup.sh --offline`.
2. Make the change, with a focused reproducer for anything that alters
   behaviour.
3. Run the checks below.
4. Update the documentation when behaviour changes, and `seed.md` when the
   shape of the project changes.
5. Run `git diff --check` before submitting.

## Checks

Use x86-64 Linux with Bash 5, GNU Make, coreutils, sed, awk, jq, binutils,
Python 3, a C11 compiler and the NIL SDK described in [the quick start](readme.md).
Packaging also needs a kit Git checkout, GNU tar and gzip.

[Build the rite and warrant interfaces](readme.md#build-the-interfaces) with the NIL SDK.
Run the [permission example](readme.md#try-a-permission-check) and compare
the output with the two lines shown. For changes to host calls, report which
operations you exercised on Anomalous.

```sh
make check
ANOMALOUS_ROOT=/path/to/exec-anomalous make check
ANOMALOUS_ROOT=/path/to/exec-anomalous make vessel
LAMBDA_ROOT=/path/to/exec-lambda make lambda
make verify-package
git diff --check
```

- `make check` runs the manifest and CLI tests, Ny and Matrix consumers,
  freestanding object inspection, document checks, C11 tests, application
  and settings checks, desk restoration in an external NIL project, and examples.
  Set `CC=clang` to choose another C compiler.
- `make darwin` uses Clang and LLVM nm to check the freestanding C
  declarations for both x86-64 Darwin consumers. Set `DARWIN_CALLER`
  to the assembly caller object to compare its imports with the first client.
  Run `make darwin-guest` for the static executable and
  `make darwin-dynamic-guest` for the executable with one dylib.
  Run `make darwin-startup-guest` for two dylibs with ordered initializers.
  Run `make darwin-discovery-guest` to verify two external programs,
  including the second client's indirect dependency. That target also
  uses Python 3. All four need `ANOMALOUS_ROOT`, the Mach-O export
  assembler and LLVM 18.
  See the [interop guide](code/interop/darwin/readme.md).
- Setting `ANOMALOUS_ROOT` adds real host assembly linkage. Use a trusted
  checkout with a populated `runtime/` and a compatible kit SDK.
- `make vessel` boots the kit wrappers under QEMU. It needs the OS build
  dependencies including its pinned Rust toolchain. It exports the OS
  commit to an isolated directory, uses that host's pinned runtime, and
  retains the passing transcript at `build/qemu_ny_vessel.log`. See the
  [decision and evidence](docs/adr/0003-vessel-links.md).
- `make html-consumer` builds Ny and Matrix clients of the optional
  [Linux HTML control](code/anomalous.html/readme.md#build-and-verify)
  without opening a display. `make html` adds WebKitGTK, HTTP and certificate
  refusal checks on a dedicated display. `make html-https` also checks a
  successful HTTPS load with a temporary CA inside a bubblewrap namespace.
- `make html-profile-consumer` checks the optional profile API with Ny
  and Matrix. `make html-profile` adds two isolated website profiles
  across client restarts on a dedicated Linux display. See the
  [profile guide](code/anomalous.html.profile/readme.md).
- `make lambda` checks Reactor search and builds real Lambda lattices with
  the upstream Ny source. Set `DIMENSION_LAMBDA_NATIVE=1` and point `NIL_SDK`
  to an SDK with record array lowering to also compare a Linux executable.
  See the [application guide](code/anomalous.application/readme.md).
- `make portable-settings` checks shared snapshots. With a matched Linux
  LLVM SDK set `DIMENSION_SETTINGS_NATIVE=1` to test both directions of
  VM and native exchange. `make properties` checks a staged Ny client and
  a private Linux host with two separate senders. Set
  `DIMENSION_PROPERTIES_NATIVE=1` to test the native client and host too.
- `make admission` checks one-use approvals in Ny and Matrix. With a Linux
  SDK that lowers record arrays, set `DIMENSION_ADMISSION_NATIVE=1` for a
  native comparison. `make fission` reads the real package declaration.
  `make fission-live` and `make fission-anomalous` use isolated QEMU sessions.
  `make a2e` tests the supported Fission and warrant functions on Linux A2E.
- `make cleanup` checks both storage verbs and refused requests against
  the isolated declaration. Set `CLEANUP_ROOT` to exercise the actual
  service declaration with the same tests.
- `make covenant` checks package approvals in Ny and Matrix. Set
  `COVENANT_ROOT` to check an external declaration. Use
  `DIMENSION_COVENANT_NATIVE=1` with a compatible LLVM SDK to compare
  the native and VM results.
- `make reactor` checks registration, selection and the command-line preview.
  [The placement tests](docs/integrations.md#reactor-placement) use
  `make photon-placement`, `make fission-placement` and `make oculus-reactor`.
  Set `DIMENSION_REACTOR_NATIVE=1` for the native comparisons.
- `make inventory` runs as part of `make check`. It exercises recovery,
  replacement and retirement of installation-bound approvals. For the
  [external checks](docs/integrations.md#installed-applications) use
  `make fission-inventory` and `make program-inventory`.
- `make uniscreen` compares SDK shortcut decisions with the actual
  [Uniscreen guest](docs/integrations.md#native-uniscreen-controls).
  It requires the OS runtime and a headless QEMU installation.
- `make wiring` checks the Studio preview with staged dependencies.
  `make oculus-wiring` drives the real connection controls in a headless
  host with a compatible Linux SDK. Set `DIMENSION_WIRING_NATIVE=1` for
  the additional native comparison on either target.
- `make consumers` exercises Monitor, Signal and Antimatter Next through Lambda.
  `make hivemind` runs a typed graph call with a graph-enabled SDK.
  See the [integration guide](docs/integrations.md) for the optional inputs.
- `make package` checks the working sources and produces a source archive
  under `build/`. `make verify-package` compares two archives byte for byte,
  extracts one, installs the supplied SDK twice offline and runs the
  extracted checks. Neither command publishes or tags a release.

### Adding a dimension

Follow [the manifest contract](code/readme.md). Pin the module in
`code/kit/catalog` and document the scope of each claim. Include the
consumer checks in the makefile and list any new files in
`code/tests/package.sh`. The v1 source distribution supports one shared
Ny module per dimension, with optional C headers. Public Ny functions
must match the proven list exactly. Keep speculative operations in the
specified list until a real consumer reaches them.

Keep generated artifacts under ignored directories. Do not commit build output,
binaries, local editor state, credentials, or test databases. The project
ignores live below the marker in [`.gitignore`](.gitignore); the baseline above
it is the corp standard and is not edited per project.

## Verify the artifact, not the source

Compiling is not working, and a declaration in the source is not a feature in
the build. Before claiming a change works, call the thing you built and read
what it actually prints. State what you ran and what it returned; if you did not
exercise a path, say that rather than implying you did.

## Decisions and scope

Architectural decisions are records, not comments in a pull request. Preserve
existing decision numbers and supersede rather than silently reinterpret.
Platform-level vocabulary needs a record before it enters the code — see
`exec-anomalous/docs/nomenclature.md`.

Experimental code belongs in clearly marked experimental areas. Document
platform and API boundaries with the evidence actually available, and do not
widen a release claim because a new declaration or test exists.

Nothing here is ever fully retired. A falsified approach is recorded as *this
implementation, at this scale, failed this way* — not as impossible. Keep the
record.

## Licensing and attribution

First-party contributions are made under this repository's
[MIT licence](license). Retain existing copyright and third-party notices, and
record the origin and licence of anything added in [`notice.md`](notice.md)
with its text under [`licenses/`](licenses).

Contributors are recognised in [`contributors.md`](contributors.md); you may add
your preferred name to the community section when submitting a contribution.
Use the [company roster](.execute/pages/corporate/roster.md) for team
credits. List each person once by name.

## File naming

Repository file names are lowercase: `license`, `readme.md`, `contributors.md`,
`notice.md`, `seed.md`.
