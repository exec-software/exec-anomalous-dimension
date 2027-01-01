<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Seed — exec-anomalous-dimension (2026-12-25)

Read this first after a context cutoff, then `readme.md`, then
`exec-anomalous/seed.md`, `exec-anomalous/docs/nomenclature.md` and
`exec-anomalous/docs/adr/0177` (the record that created this repository).

## What this repository is

The **Anomalous application development kit**: the public, developer-facing
interfaces to the kernel and the backend systems, so that people outside this
organization can build applications on the whole OS. Windows SDK in ambition
rather than Linux headers — tools and records as well as declarations.

Created 2026-12-23 from `exec-anomalous-canon-template`, at the owner's
instruction, early on purpose: the kit is meant to be built *alongside* the
system, not reconstructed from it afterwards.

## Dimension — the term

A **dimension** is a collection of APIs and code a program enters to gain
capability: library, framework and SDK, static and dynamic, all one word here.

Chosen for the verbs, which those words never had. You **open** a dimension —
bind it, reflect over it, load it at run time — and what it describes becomes
sayable. You **close** it and it stops being sayable. A library is a book you
read from; a dimension is a space you enter and leave, and being reflective is
part of what it is rather than a feature bolted on.

It also follows the shape architecture: data on Anomalous is a shape rather
than a pile of units, and the question worth asking is what a thing gives you
and where else it can be used. A dimension is that applied to capability — a
region of what can be said, not a list of symbols to link.

### The collision with `grimoire`, and how it is settled

ADR 0172 defined **grimoire** as "library (static or dynamic): linked code
other artifacts bind against, carrying no execution authority of its own",
which is exactly what `dimension` now names. The owner's instruction was to
rename static and dynamic libraries as dimensions, so **dimension supersedes
grimoire as the term**, and ADR 0177 records that.

One separate migration remains pending. `grimoire` is also a
**repository category** in the ADR 0172 naming scheme
(`exec-anomalous-<category>-<name>`, cloned to `<category>/<name>/`), with two
live private repos under it — `exec-anomalous-grimoire-effigy` and
`exec-anomalous-grimoire-matrix` — and a submodule path in the main tree.
Renaming the term is a decision; renaming the category moves repositories and
breaks submodule paths, which is mechanical work with a blast radius and was
deliberately not bundled into the same change. Until it happens, the term is
`dimension` and the category is still `grimoire`.

Note this repository is itself named against the scheme: `exec-anomalous-
dimension`, with no category, because the owner named it directly and because
the kit is not one library among others — it is the public face of all of
them.

## Working state on 2026-12-29

Use [the quick start](readme.md), [the manifest contract](code/readme.md)
and [the qualification record](docs/adr/0001-verify-dimension-reach.md).
The source kit still carries `v1-rc.1`. No stable tag or general OS
application host has been qualified.

- [The catalog](code/kit/catalog) selects the distributed modules and pins
  their versions. Other directories may be in development independently.
- `anomalous.rite` exposes seven operations through the fixed Ny vessel
  host. Physical input and arbitrary pixel buffers remain outside this
  interface. The [link proof](docs/adr/0003-vessel-links.md) exercises
  declaration, send, purpose denial, retry and an unattended send denial.
- `anomalous.warrant` has five local functions and five named policy
  decisions. Interrupt is a kit consequence and grantability comes from
  the calling application. Neither is inferred from a kernel number.
- `anomalous.document` validates bounded text and checks the identity and
  version of an acknowledged save. The service connection belongs to the
  caller.
- [`anomalous.editor`](code/anomalous.editor/readme.md) checks local UTF-8
  edits and saves against a snapshot in a host-selected Linux directory.
  [ADR 0093](docs/adr/0093-hosted-editor-documents.md) covers the hosted
  scope. Run `make editor` for the Ny and Matrix checks.
- `anomalous.application` previews composable packages and their context.
  The [Lambda adapter](code/bridges/lambda.ny) constructs a real host
  catalogue and layout. It does not install an image or run a desktop.
- `anomalous.desk` models tabs, UNIBAR metadata, drawer placement and
  system inlays. Its command catalogue supports search and shortcut
  remapping. [ADR 0012](docs/adr/0012-desk-removal-and-free-placement.md) covers
  `remove_desk`, menu invalidation and free placement on a host field.
  [ADR 0018](docs/adr/0018-desk-reordering.md) defines `move_desk` and
  the final index for a tab drop. The host retains dispatch authority.
- [`anomalous.folder`](code/anomalous.folder/readme.md) is an optional
  window-owned folder picker for hosted Ny and Matrix clients.
  [ADR 0098](docs/adr/0098-window-folder-picker.md) covers the request
  lifecycle. A selection alone cannot authorize filesystem access.
- `anomalous.html` is an optional Linux source preview. [ADR 0010](docs/adr/0010-explicit-web-navigation.md)
  covers explicit HTTP and HTTPS navigation for Photon. Embedded applications
  retain the choice to ignore all navigation requests. [ADR 0011](docs/adr/0011-hosted-html-consumers.md)
  covers staging the module, independent views and offline TLS verification.
  [ADR 0019](docs/adr/0019-optional-website-profiles.md) adds the separate
  `anomalous.html.profile` extension for persistent Linux website storage.
- `anomalous.admission` binds approvals and receipts to a revocable
  session. `anomalous.properties` binds a declared preference to the same
  session. [ADR 0006](docs/adr/0006-application-properties.md) explains the
  Linux process checks and the remaining authentication boundary.
- [`anomalous.permissions`](code/anomalous.permissions/readme.md) shows
  known requests and current grants and resolves separate review and
  revocation destinations. [ADR 0097](docs/adr/0097-permissions-hub.md)
  covers the host boundary. Run `make permissions` for both languages.
- `anomalous.cleanup` checks explicit preview and attended apply
  approvals. [ADR 0013](docs/adr/0013-cleanup-approval.md) describes
  the provider's ticket ownership and the limits of the hosted checks.
- `anomalous.covenant` separates a local package check from an attended
  update or rollback. [ADR 0017](docs/adr/0017-covenant-approval.md)
  covers the environment generation, plan digest and provider obligations.
- `anomalous.network` decodes one host-supplied device report, address
  exchange or ordered firewall observation. [ADR 0050](docs/adr/0050-network-observations.md)
  documents the three read permissions and the missing live channel.
- [`anomalous.presentation`](code/anomalous.presentation/readme.md)
  separates placement, paint and input for Atom controls. Run
  `./dimension presentation` for a hosted example.
  [ADR 0092](docs/adr/0092-atom-presentation.md) covers its limits.
- [`anomalous.tutor`](code/anomalous.tutor/readme.md) binds a reviewed
  guide to one host session and checks the person's activation against
  the current control. [ADR 0096](docs/adr/0096-hosted-tutor-guides.md)
  covers ticket retirement and limits. Run `make tutor` for both languages.
- `anomalous.wiring` is the trusted host's one-slot delivery API for
  two live card instances. [ADR 0007](docs/adr/0007-hosted-wiring.md)
  covers the attended connection, scoped purpose, session withdrawal and
  separate Oculus and A2E checks. Verb admission remains independent.
- `anomalous.reactor` builds a session's menu of installed cards and
  checks selections against the live desk. [ADR 0016](docs/adr/0016-reactor-placement.md)
  covers whole-view placement, the Fission and Oculus checks and the
  remaining platform work for installation and launch.
  [ADR 0085](docs/adr/0085-workbench-strip.md) adds two-level workbench
  navigation over visible desk tabs and restores the selected UNIBAR context.
- `anomalous.inventory` remembers reviewed editions in a private Linux
  directory. Restart requires fresh verification. Replacement retires
  the old menu and installation-bound approvals. [ADR 0009](docs/adr/0009-application-inventory.md)
  covers the limits of this host API and the remaining installer work.
- `anomalous.settings` supports in-memory and durable settings on a trusted
  Linux host. `open_portable_settings` exchanges NUL-free text, integers
  and booleans between interpreted and native workers. [ADR 0004](docs/adr/0004-hosted-settings.md) covers recovery.
  [ADR 0002](docs/adr/0002-application-packages.md) covers guest admission
  and production acceptance criteria.
- Matrix imports Ny directly. Rite and warrant share C11 and C++20 headers.
  The kit reader supports opening, inspecting and closing a snapshot. C
  bindings also check callback availability and invalidate copied handles
  on close. Static code remains linked.
- The [Darwin header](code/interop/darwin/readme.md) declares three C
  calls for a separate x86-64 guest. `make darwin` checks the compiler's
  external names. `make darwin-guest` verifies the [static link](docs/adr/0052-darwin-c-guest.md)
  and `make darwin-dynamic-guest` verifies [one dynamic dependency](docs/adr/0053-darwin-dynamic-guest.md).
  `make darwin-startup-guest` verifies [two libraries and ordered initialization](docs/adr/0054-darwin-startup-guest.md).
  `make darwin-discovery-guest` runs [two external clients on one disk](docs/adr/0055-darwin-discovery-guest.md)
  and checks that the loader follows a dependency named only by a library.
  `make darwin-main-guest` runs [a C program that returns from main](docs/adr/0058-darwin-main-guest.md)
  after a single successful write. `make darwin-writes-guest` checks
  [the same greeting in three calls](docs/adr/0059-darwin-writes-guest.md).
  `make darwin-process-guest` checks [arguments and environment entries](docs/adr/0071-darwin-process-guest.md)
  with two launch files and a single executable.
  Each guest test runs at 96 and 320 MiB with one thread per client.
- `./dimension check` verifies manifests against compiler reflection.
  `make check` runs consumers. `make vessel` exercises the Ny wrappers
  inside an isolated OS image. `make verify-package` checks reproducibility
  and a fresh offline install. Commands are in [contributing.md](contributing.md).

## Remaining work

The original checks run on a clean SDK at NIL Framework revision `167ae3a`.
That SDK skips editor reflection and consumers because it predates verified
rooted I/O. Use `7666887` or a compatible SDK to include the editor checks.
The OS pins a different runtime, built with uncommitted inputs. Replacing
and qualifying that pin is separate work in the OS repository.

The console development profiles support a single embedded application
or up to eight reviewed programs delivered after boot. Add transport
for sessions, documents and semantic surfaces only with end-to-end
proofs. [ADR 0025](docs/adr/0025-clang-vessel-builds.md) qualifies a C23
and C++23 helper in the Ny fixture. [ADR 0026](docs/adr/0026-vessel-standard-library.md)
adds a bounded library and optional GNU header support.
[ADR 0021](docs/adr/0021-vessel-storage-reuse.md) enables C and C++
storage reuse in the same region as Ny.
[ADR 0022](docs/adr/0022-c-entry-and-console.md) adds both ordinary C
entry signatures and bounded console formatting.
[ADR 0023](docs/adr/0023-hag-info-vessel.md) boots a separately linked
HAG Info ELF in a dedicated QEMU test with an exact output contract.
[ADR 0024](docs/adr/0024-console-vessel.md) runs independent programs
with console and exit rights and checks their QEMU transcripts in the kit.
[ADR 0027](docs/adr/0027-post-boot-console.md) lets the host select and
repeat reviewed ELFs after boot. Installing applications or adding a new
identity without rebuilding the disk remains open.
[ADR 0028](docs/adr/0028-integer-conversions.md) adds checked integer text
conversion and verifies the lifetime of the task's C and C++ error state.
[ADR 0029](docs/adr/0029-launch-input.md) supplies one read-only snapshot
per selected launch. The original HAG Info entry can report a captured
render node. [ADR 0080](docs/adr/0080-writable-streams.md) adds task-local
temporary files and a single caller-selected result saved after a successful
boot session. [ADR 0086](docs/adr/0086-console-result.md) raises the
optional result limit to 64 KiB on the expanded loader. A general
filesystem and live device access remain open.
[ADR 0030](docs/adr/0030-integer-ranges.md) adds C locale byte operations
and C++ integer conversions over bounded character ranges.
[ADR 0031](docs/adr/0031-descriptor-output.md) lets the unchanged NDK
sample send counted text to the console. [ADR 0032](docs/adr/0032-cmake-vessel-builds.md)
adds CMake, static libraries, ordinary C++ main and offline linking.
[ADR 0043](docs/adr/0043-program-termination.md) returns explicit C and
C++ exits through Ny and provides separate normal and quick handlers.
[ADR 0045](docs/adr/0045-initialized-state.md) restores writable initializers.
[ADR 0046](docs/adr/0046-integer-atomics.md) tests single-task integer atomics.
[ADR 0047](docs/adr/0047-assertions.md) adds assertion diagnostics.
[ADR 0048](docs/adr/0048-cpython-table.md) checks CPython's generated
built-in table. [ADR 0049](docs/adr/0049-cpython-objects.md) compares
object headers and reference operations.
[ADR 0056](docs/adr/0056-expanded-console.md) adds the expanded console
layout and a 16-bit histogram comparison.
[ADR 0057](docs/adr/0057-mixed-language-features.md) checks selected
C23 and C++23 features across C linkage.
[ADR 0060](docs/adr/0060-console-startup.md) supplies arguments, environment
values and named files per launch.
[ADR 0061](docs/adr/0061-gnu-strings.md) runs the NIL compiler's binding
classifier with GNU owning strings.
[ADR 0062](docs/adr/0062-utc-calendar.md) covers UTC dates and a fixed
launch timestamp. [ADR 0063](docs/adr/0063-cxx-lifetimes.md) adds
C++ static initialization and ordered cleanup.
[ADR 0064](docs/adr/0064-hag-memory.md) measures the word counter's
arena and stack writes under memory pressure.
[ADR 0065](docs/adr/0065-x87-sse2.md) selects a dedicated floating-point
loader for reviewed C and C++ programs.
[ADR 0066](docs/adr/0066-scalar-math.md) covers scalar math in C and C++.
[ADR 0067](docs/adr/0067-floating-format.md) specifies decimal output
and nearest-even rounding for binary64.
[ADR 0068](docs/adr/0068-floating-input.md) covers direct conversion
of decimal and hexadecimal input to float and double.
[ADR 0069](docs/adr/0069-nonlocal-jumps.md) adds C and C++ nonlocal
jumps for HAG's archived allocator tests.
[ADR 0070](docs/adr/0070-cpython-numeric-abi.md) passes live CPython
numeric objects to a target-compiled C reader on Linux and compares raw
records in the guest.
[ADR 0072](docs/adr/0072-cxx-rtti.md) uses LLVM libc++abi for C++ type
information and dynamic casts across archives.
[ADR 0073](docs/adr/0073-cxx-exceptions.md) uses LLVM libunwind and
libc++abi to unwind through C and C++ frames and run destructors.
[ADR 0074](docs/adr/0074-checked-errors.md) keeps checked container
errors catchable across GNU and bundled header profiles.
[ADR 0075](docs/adr/0075-stack-usage.md) reports observed stack write
depth from the Ny entry through normal shutdown on all three layouts.
[ADR 0076](docs/adr/0076-incomplete-type-identity.md) covers pointer
identity when an archive sees only a forward declaration.
The [portability roadmap](docs/roadmap.md#production-cross-porting)
describes the remaining runtime work.

A metadata close and C callback release do not unload executable code.
Dynamic loading, executable lifetime and kernel revocation need explicit
OS contracts. The pending repository category rename remains a separate
cross-repository operation.
