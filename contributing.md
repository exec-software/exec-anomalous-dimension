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
Python 3, C11 and C++23 compilers and the NIL SDK described in [the quick start](readme.md).
Packaging also needs a kit Git checkout, GNU tar and gzip.

[Build the rite and warrant interfaces](readme.md#build-the-interfaces) with the NIL SDK.
Run the [permission example](readme.md#try-a-permission-check) and compare
the output with the two lines shown. For changes to host calls, report which
operations you exercised on Anomalous.

```sh
make check
ANOMALOUS_ROOT=/path/to/exec-anomalous make check
ANOMALOUS_ROOT=/path/to/exec-anomalous make vessel
ANOMALOUS_ROOT=/path/to/exec-anomalous make cc cc-gnu cc-vessel
ANOMALOUS_ROOT=/path/to/console-enabled-os ANOMALOUS_TEST_GXX=1 make cc-console
ANOMALOUS_ROOT=/path/to/loader-enabled-os make cc-loader
make cc-file
ANOMALOUS_ROOT=/path/to/assembled-os make cc-exit-guest
make cc-charconv
ANOMALOUS_ROOT=/path/to/assembled-os HAG_ROOT=/path/to/exec-hag make cc-ports
ANOMALOUS_ROOT=/path/to/assembled-os make cc-cmake
ANOMALOUS_ROOT=/path/to/assembled-os HAG_ROOT=/path/to/exec-hag make cc-cmake-guest
ANOMALOUS_ROOT=/path/to/snapshot-enabled-os HAG_ROOT=/path/to/exec-hag make cc-input
LAMBDA_ROOT=/path/to/exec-lambda make lambda
make verify-package
git diff --check
```

- `make check` runs the manifest and CLI tests, Ny and Matrix consumers,
  freestanding object inspection, document checks, C11 tests, application
  and settings checks, desk restoration in an external NIL project, and examples.
  Set `CC` and `CXX` to select compilers for the C11 and C++20/23 checks.
- `make cc` needs `nilcc` with `-ffunction-sections` and Clang 18 or later.
  It checks hosted code, allocation, resizing, reuse alongside live Ny
  storage, and failure on exhaustion. It uses `ANOMALOUS_ROOT` for the full
  ELF link. `make cc-gnu` also checks
  the optional GNU headers described in [ADR 0026](docs/adr/0026-vessel-standard-library.md).
  `make cc-vessel` boots the mixed helper in a temporary OS checkout with
  its pinned runtime. Each successful comparison allocates and releases
  320 snapshots. See [ADR 0021](docs/adr/0021-vessel-storage-reuse.md).
  The default revision is `21f7364c`. Use `ANOMALOUS_REVISION=HEAD` with a
  populated split checkout. Set `ANOMALOUS_RUNTIME` to select a matching
  runtime outside the checkout. See [ADR 0025](docs/adr/0025-clang-vessel-builds.md).
- `make cc-standards` checks C23 `constexpr` and C++23 `if consteval` on
  Linux and Anomalous. Select a capable Clang through `NIL_CLANG`.
  See [ADR 0057](docs/adr/0057-mixed-language-features.md).
- `make cc-console` checks the shared console profile and the transcript
  verifier. Add `HAG_ROOT` for the archived C utility. See
  [the console instructions](docs/integrations.md#run-a-reviewed-console-elf).
- `make cc-integer` compares freestanding C23 integer parsing to a Linux
  libc with binary prefix support. It includes inputs ending at a page
  boundary. [ADR 0028](docs/adr/0028-integer-conversions.md) explains the
  target's error state and the repeated launch test.
- `make cc-loader` builds a catalog and exercises selected and repeated
  launches, the 64 KiB boundary, failed admissions and offline transcripts.
  Set `HAG_ROOT` to include the archived utility in the same boot. See
  [the loader instructions](docs/integrations.md#launch-programs-after-boot).
- `make cc-data` checks rejection and output preservation for writable
  initializers. `make cc-data-guest` compares compact and large mixed
  C and C++ launches with Linux. Set `ANOMALOUS_TEST_GXX=1` to include
  GNU C++ atomic operations. See [ADR 0045](docs/adr/0045-initialized-state.md)
  and [ADR 0046](docs/adr/0046-integer-atomics.md).
- `make cc-arena` checks full arenas, padding reuse and moving resizes
  across live Ny allocations on all three layouts. See
  [ADR 0079](docs/adr/0079-arena-search.md).
- `make cc-expanded` checks three memory layouts on one disk. It compares a
  16-bit histogram with Linux and Python, exercises a 60 KiB stack buffer
  and fills and reuses a 256 KiB arena. See [ADR 0056](docs/adr/0056-expanded-console.md).
- `make cc-expanded-limits` checks the last byte of code, state and input
  twice in one boot with a 256 KiB ELF. Pass `--stress` to
  `./code/tests/cc-expanded-limits.sh` for eight maximum-size launches.
- `make cc-large` checks compact and large programs on the same post-boot disk,
  including full-size allocation, input and state reuse. `make cc-hag-words`
  also needs `HAG_ROOT`, CMake and Ninja. It compares word counts and
  error handling with a hosted build using the pinned HAG C allocator.
  See [ADR 0038](docs/adr/0038-large-console-layout.md).
- `make cc-hag-usage` uses the same prerequisites as `cc-hag-words`.
  It reports HAG occupancy, NIL reservation and observed stack writes,
  then tests full-arena reuse. See [ADR 0064](docs/adr/0064-hag-memory.md).
- `make cc-exit` checks termination headers and repeated entry on Linux.
  `make cc-exit-guest` adds hosted and booted C and C++ comparisons,
  including termination inside a nested call, automatic destruction on
  return and task reuse after abort. See [ADR 0043](docs/adr/0043-program-termination.md).
- `make cc-assert` verifies C and C++ assertion diagnostics, repeated
  inclusion, disabled checks and task cleanup. See
  [ADR 0047](docs/adr/0047-assertions.md).
- `make cc-heap-model` checks [live and peak allocation counts](docs/adr/0091-heap-usage.md)
  after 49,152 operations on Linux against the actual freestanding allocator.
  `make cc-heap-usage` adds guest runs with a static-lifetime driver.
- `make cc-arena-usage` checks the [arena report](docs/integrations.md#measure-arena-reservations)
  across the three layouts, exit paths and the console record limit.
- `make cc-stack-usage` observes known writes across all three layouts,
  from initialization through destruction. `make cc-checked-usage` adds
  a GNU container application with exception handling on the expanded
  x87/SSE2 loader. See [ADR 0075](docs/adr/0075-stack-usage.md).
- `make cc-a2e-pattern` compares the [A2E adapter](docs/integrations.md#run-the-a2e-pattern-adapter)
  with the upstream SDK and Linux on 39 requests. Set `A2E_ROOT` and
  `NIL_COMPILER_ROOT` to the pinned source trees. Include it in `cc-ports`
  with `ANOMALOUS_TEST_A2E_PATTERN=1`.
- `make cc-deque` checks GNU deque block reuse, insertions and erasure
  on the plain and exception profiles. See [ADR 0082](docs/adr/0082-gnu-deque.md).
- `make cc-ostream` compares an application and archive built with
  different C++ header profiles and checks failures on the console.
  `make cc-nil-contracts` runs the two [upstream NIL C++ suites](docs/integrations.md#run-the-nil-compiler-contract-tests)
  with the expanded floating-point loader and exception support. Set
  `NIL_FRAMEWORK_ROOT` to the pinned framework checkout. Both checks
  need GNU 13 or 14 headers. See [ADR 0081](docs/adr/0081-console-streams.md).
- `make cc-checked` compares a GNU container caller and a bundled-header
  archive with Linux on the expanded x87/SSE2 console. It needs NIL with
  exception support and matching GNU 13 or 14 headers. See
  [ADR 0074](docs/adr/0074-checked-errors.md).
- `make cc-exceptions-link` checks Make and CMake with and without unwind
  support, including invalid links and preservation of earlier executables.
  `make cc-exceptions` adds a C bridge, static archive, catches, rethrows,
  cleanup and task failure on the expanded x87/SSE2 console.
  Set `ANOMALOUS_TEST_EXCEPTIONS=1` for the same checks in `make cc-ports`.
  See [ADR 0073](docs/adr/0073-cxx-exceptions.md).
- `make cc-rtti` compares C++ runtime type checks with Linux and runs two
  failure cases on the expanded console. It needs NIL with `--rtti`, CMake
  and Ninja. Set `ANOMALOUS_TEST_GXX=1` to compare GNU and bundled headers
  or `ANOMALOUS_TEST_RTTI=1` to include it in `make cc-ports`.
  See [ADR 0072](docs/adr/0072-cxx-rtti.md).
- `make cc-python-table` needs a matching CPython development installation.
  It compares the built-in module table and, with CPython 3.12, object
  layout and inline reference operations with Linux. To include
  the offline link check in `make verify-package`, set `ANOMALOUS_TEST_PYTHON=1`.
  See [ADR 0048](docs/adr/0048-cpython-table.md).
- `make cc-python-numeric` needs the floating-point loader plus CPython
  3.12 headers and its shared development library on Linux. Use
  `ANOMALOUS_TEST_PYTHON_NUMERIC=1` for the numeric probe in `make cc-ports`
  and `make verify-package`. See [ADR 0070](docs/adr/0070-cpython-numeric-abi.md).
- `make cc-setjmp` compares nested C and C++ jumps at three optimization
  levels. `make cc-hag-slab` also needs `HAG_ROOT`. Both tests use the
  large console loader and QEMU. Their scripts accept `--link-only`
  for offline verification. See [ADR 0069](docs/adr/0069-nonlocal-jumps.md).
- `make cc-hag-standalone` needs `HAG_ROOT`, `ANOMALOUS_ROOT`, GNU patch
  and QEMU. It compares HAG's standalone regression and a forced early
  exit with a Linux reference. See [ADR 0044](docs/adr/0044-hag-standalone-allocator.md).
- `make cc-sort` compares sorting and binary search with the host library.
  `make cc-sort-guest` adds a mixed C and C++ launch and the C23
  [score reader](code/examples/rank.c) using the large layout.
- `make cc-gnu-projects` combines Dimension streams and integer parsing
  with GNU containers. It checks mixed Make builds, CMake reconfiguration
  and direct link equivalence. See [ADR 0042](docs/adr/0042-gnu-project-headers.md).
- `make cc-vector` tests the [GNU vector profile](docs/adr/0041-gnu-vector.md)
  with GNU 13 or 14 and the large-layout OS. It compares percentile reports
  and checks destruction, over-alignment and recovery from failed allocation.
- `make cc-lifetimes` compares constructor and destructor order across
  translation units with Linux. Use GNU 13 or 14, a NIL driver with
  `--static-lifetimes` and the large layout. For offline checks, run
  `./code/tests/cc-lifetimes.sh --link-only`. See [ADR 0063](docs/adr/0063-cxx-lifetimes.md).
- `make cc-string` checks owning strings, storage reuse and recovery after
  three failures with GNU 13 or 14. Set `NIL_COMPILER_ROOT` to the
  [pinned compiler checkout](docs/integrations.md#build-the-nil-binding-classifier)
  for `make cc-bindings`. Both tests support `--link-only` from their
  scripts. See [ADR 0061](docs/adr/0061-gnu-strings.md).
- `make cc-string-view` uses GNU 13 or 14, the large binding and the
  post-boot loader. It compares text parsing with the hosted reader
  and checks task recovery after out-of-range access. See
  [ADR 0039](docs/adr/0039-gnu-string-view.md).
- `make cc-make` checks GNU Make compile and link recipes, generated
  dependencies, debug lookup and failed builds. See [ADR 0037](docs/adr/0037-gnu-make-driver.md).
- `make cc-cmake` uses CMake, Ninja and Unix Makefiles with an installed
  profile or `ANOMALOUS_ROOT`. Set `ANOMALOUS_TEST_GXX=1` for GNU header
  dependency checks. `make cc-cmake-guest` boots the counter, a C++ argument
  probe and the pinned NDK C example. Set `HAG_ROOT` to add HAG Info and
  the allocator. See [ADR 0032](docs/adr/0032-cmake-vessel-builds.md).
- `make cc-charconv` compares the freestanding C++ integer conversions to
  the hosted C++ library across eleven types and 35 bases. It also checks
  constant evaluation in C++17, C++20, C++23 and experimental C++26 modes.
  See [ADR 0030](docs/adr/0030-integer-ranges.md).
- `make cc-streams` exercises the standard streams and descriptors in
  both C and C++. `make cc-streams-guest` runs the line filter under
  QEMU with the snapshot-enabled OS.
- `make cc-file` exercises the freestanding C and C++ streams on Linux.
  `make cc-input` also boots the [snapshot-enabled loader](docs/integrations.md#supply-a-file-to-one-launch)
  and checks that each launch gets only its selected data. Set `HAG_ROOT`
  for a hosted comparison and guest runs with valid and malformed records.
  `make cc-hag-snapshot` builds the application and its reference separately.
- `make cc-fp` needs the x87/SSE2 NIL driver, matching OS, GNU 13 or 14,
  `HAG_ROOT`, CMake, Ninja and QEMU. Set `NIL_COMPILER_ROOT` to include
  the binary32 comparison. Use `ANOMALOUS_TEST_FP=1` for these checks
  in `make cc-ports`. Run `make cc-math`, `make cc-fp-format`,
  `make cc-fp-parse` or `make cc-statistics` for the individual Linux
  comparisons and guest runs. Each script accepts `--link-only` for
  offline verification. See [ADR 0065](docs/adr/0065-x87-sse2.md).
- `make cc-calendar` compares 400 years of dates with Linux. Run
  `make cc-time` for launch samples, errors and isolation in QEMU or
  `./code/tests/cc-time.sh --link-only` with an installed large binding.
  See [ADR 0062](docs/adr/0062-utc-calendar.md).
- `make cc-startup` compares a C and C++ file comparison tool with Linux.
  It checks isolation across eight launches, a full snapshot, raw input
  and recovery after malformed records. With an installed large binding,
  run `./code/tests/cc-startup.sh --link-only` for the offline checks.
  See [ADR 0060](docs/adr/0060-console-startup.md).
- `make cc-descriptors` checks [descriptor I/O](docs/integrations.md#use-file-descriptors)
  on launch snapshots and the granted output with mixed C and C++.
- `make cc-compact-headers` checks [shared Ny request headers](docs/adr/0089-compact-headers.md)
  with the current binding. Set `HAG_ROOT` to include the compact HAG
  Info guest and `ANOMALOUS_TEST_COMPACT_HEADERS=1` to include the target
  in `cc-ports`.
- `make cc-zpipe` runs [zpipe with the Nibz zlib archive](docs/integrations.md#compress-and-recover-a-file)
  on Linux and in five guest boots. Set `NIBZ_ROOT` and optionally
  `ZPIPE_SOURCE`. Set `ANOMALOUS_TEST_ZPIPE=1` for `cc-ports` and
  the offline host and link checks in `verify-package`.
- `make cc-result` compares binary stdout and sparse descriptor updates
  with Linux. It needs the [ELF3 loader](https://github.com/exec-software/exec-anomalous/pull/93).
  Include it in `cc-ports` with `ANOMALOUS_TEST_RESULT=1`. Run
  `code/tests/cc-result.sh --link-only` to check the app without QEMU.
- `make cc-writable cc-stdout-file` compares binary files, temporary
  streams and redirected stdout with Linux. Run each script with
  `--link-only` for offline checks. See [ADR 0080](docs/adr/0080-writable-streams.md).
- `make cc-debug` checks Debug and RelWithDebInfo builds using the
  [NIL driver with DWARF support](docs/adr/0034-host-debug-companions.md),
  CMake, Ninja and GNU binutils.
- `make cc-hag-registry` compares the pinned C registry's hosted and
  guest selections. It requires `HAG_ROOT`, `ANOMALOUS_ROOT` and the
  debug build prerequisites. See [ADR 0036](docs/adr/0036-hag-driver-registry.md).
- `make cc-hag` requires `HAG_ROOT` and `ANOMALOUS_ROOT`. It compiles
  HAG Info without changing its source, links an independent vessel
  and compares the Linux test output with the hosted reference.
  `make cc-hag-vessel` also needs GNU patch, the pinned OS tools,
  Python 3 and QEMU with TCG tracing. It boots a changed title as a
  negative control before booting the original executable. See
  [the integration guide](docs/integrations.md#compile-an-existing-c-application).
- `make darwin` uses Clang and LLVM nm to check the freestanding C
  declarations for all five x86-64 Darwin programs. Set `DARWIN_CALLER`
  to the assembly caller object to compare its imports with the first client.
  Run `make darwin-guest` for the static executable and
  `make darwin-dynamic-guest` for the executable with one dylib.
  Run `make darwin-startup-guest` for two dylibs with ordered initializers.
  Run `make darwin-discovery-guest` to verify two external programs,
  including the second client's indirect dependency. That target also
  uses Python 3. Use `make darwin-main` to check the C entry and its
  single import, then `make darwin-main-guest` to verify a normal return
  from `main`. Use `make darwin-writes` and `make darwin-writes-guest`
  for the variant that sends the same line in three calls.
  Use `make darwin-process` to inspect the argument and environment
  example. Run `make darwin-process-guest` to launch that executable with
  two input files and cross-check the logs. Run the guest targets one
  at a time. All seven need `ANOMALOUS_ROOT`, the Mach-O export
  assembler and LLVM 18.
  See the [interop guide](code/interop/darwin/readme.md).
- Setting `ANOMALOUS_ROOT` adds real host assembly linkage. Use a trusted
  checkout with a populated `runtime/` and a compatible kit SDK.
- `make vessel` boots the kit wrappers under QEMU. It needs the OS build
  dependencies including its pinned Rust toolchain. It exports the OS
  commit to an isolated directory, uses that host's pinned runtime, and
  retains the passing transcript at `build/qemu_ny_vessel.log`. See the
  [decision and evidence](docs/adr/0003-vessel-links.md).
- `make folder` checks the optional [folder picker](code/anomalous.folder/readme.md)
  in Ny and Matrix. Use an SDK with `nil.std.ui.choose_folder` and set
  `DIMENSION_FOLDER_NATIVE=1` for a native comparison. The separate
  `make folder-linux` check exercises a window containing an HTML view
  on an isolated display. It also needs the WebView sources and provider.
  The default checks cover discovery and refusal on an older SDK.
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
- `make permissions` runs as part of `make check`. It checks staged Ny
  and Matrix clients and the [permission review example](code/examples/permissions.ny).
  The strict interpreter also tests embedded NULs. Use
  `DIMENSION_PERMISSIONS_NATIVE=1` with a compatible LLVM SDK to
  compare the shared cases with native results.
- `make cleanup` checks both storage verbs and refused requests against
  the isolated declaration. Set `CLEANUP_ROOT` to exercise the actual
  service declaration with the same tests.
- `make covenant` checks package approvals in Ny and Matrix. Set
  `COVENANT_ROOT` to check an external declaration. Use
  `DIMENSION_COVENANT_NATIVE=1` with a compatible LLVM SDK to compare
  the native and VM results.
- `make hardware` checks [hardware readings](code/anomalous.hardware/readme.md)
  with staged Ny and Matrix clients and replaces a test installation under
  a pending grant. Set `DIMENSION_HARDWARE_NATIVE=1` to compare native output
  and inventory bytes with the strict VM.
- `make editor` runs as part of `make check`. It tests a staged Ny client
  and the [Matrix editor](code/examples/editor.matrix) in fresh Linux
  directories. The Ny checks include an oversized file and links to
  files outside the directory. Use `DIMENSION_EDITOR_NATIVE=1 make editor`
  with an LLVM SDK that supports verified rooted snapshots natively.
  The original clean NIL `167ae3a` SDK lacks verified rooted I/O. On this
  revision `make check` reports the skipped editor checks. An explicit
  `make editor` still fails and explains the missing capability.
- `make network` stages Ny and Matrix clients and checks the captured
  network and firewall reports. Set `DIMENSION_NETWORK_NATIVE=1` for a
  native comparison or `DIMENSION_NETWORK_IMAGE` to boot a trusted
  [ordinary Anomalous image](code/anomalous.network/readme.md#verify).
- `make presentation` runs the [Atom example](code/examples/presentation.ny)
  and checks staged Ny and Matrix consumers in the strict VM. Set
  `DIMENSION_PRESENTATION_NATIVE=1` with a Linux LLVM SDK to compare
  native output. `make verify-package` compares the shipped presentation
  sources with the checkout and repeats the checks in the extracted kit.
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
- `make tutor` checks staged guide consumers, user activation, cancellation
  and replay, plus the [interactive menu](code/examples/tutor.ny).
  Set `DIMENSION_TUTOR_NATIVE=1` for the native comparison. The strict VM
  checks run as part of `make check`.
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
