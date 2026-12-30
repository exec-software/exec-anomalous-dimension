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

## Working state on 2026-12-28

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
- `anomalous.application` previews composable packages and their context.
  The [Lambda adapter](code/bridges/lambda.ny) constructs a real host
  catalogue and layout. It does not install an image or run a desktop.
- `anomalous.desk` models tabs, UNIBAR metadata, drawer placement and
  system inlays. Its command catalogue supports search and shortcut
  remapping. [ADR 0012](docs/adr/0012-desk-removal-and-free-placement.md) covers
  `remove_desk`, menu invalidation and free placement on a host field.
  [ADR 0018](docs/adr/0018-desk-reordering.md) defines `move_desk` and
  the final index for a tab drop. The host retains dispatch authority.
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
- `anomalous.cleanup` checks explicit preview and attended apply
  approvals. [ADR 0013](docs/adr/0013-cleanup-approval.md) describes
  the provider's ticket ownership and the limits of the hosted checks.
- `anomalous.covenant` separates a local package check from an attended
  update or rollback. [ADR 0017](docs/adr/0017-covenant-approval.md)
  covers the environment generation, plan digest and provider obligations.
- `anomalous.wiring` is the trusted host's one-slot delivery API for
  two live card instances. [ADR 0007](docs/adr/0007-hosted-wiring.md)
  covers the attended connection, scoped purpose, session withdrawal and
  separate Oculus and A2E checks. Verb admission remains independent.
- `anomalous.reactor` builds a session's menu of installed cards and
  checks selections against the live desk. [ADR 0016](docs/adr/0016-reactor-placement.md)
  covers whole-view placement, the Fission and Oculus checks and the
  remaining platform work for installation and launch.
- `anomalous.inventory` remembers reviewed editions in a private Linux
  directory. Restart requires fresh verification. Replacement retires
  the old menu and installation-bound approvals. [ADR 0009](docs/adr/0009-application-inventory.md)
  covers the limits of this host API and the remaining installer work.
- `anomalous.settings` supports in-memory and durable settings on a trusted
  Linux host. `open_portable_settings` exchanges NUL-free text, integers
  and booleans between interpreted and native workers. [ADR 0004](docs/adr/0004-hosted-settings.md) covers recovery.
  [ADR 0002](docs/adr/0002-application-packages.md) covers guest admission
  and production acceptance criteria.
- Matrix imports Ny directly. Rite and warrant include C11 headers.
  The kit reader supports opening, inspecting and closing a snapshot. C
  bindings also check callback availability and invalidate copied handles
  on close. Static code remains linked.
- The [Darwin header](code/interop/darwin/readme.md) declares three C
  calls for a separate x86-64 guest. `make darwin` checks the compiler's
  external names. `make darwin-guest` verifies the [static link](docs/adr/0022-darwin-c-guest.md)
  and `make darwin-dynamic-guest` verifies [one dynamic dependency](docs/adr/0023-darwin-dynamic-guest.md).
  `make darwin-startup-guest` verifies [two libraries and ordered initialization](docs/adr/0024-darwin-startup-guest.md).
  `make darwin-discovery-guest` runs [two external clients on one disk](docs/adr/0025-darwin-discovery-guest.md)
  and checks that the loader follows a dependency named only by a library.
  Every test runs at 96 and 320 MiB with one thread per client.
- `./dimension check` verifies manifests against compiler reflection.
  `make check` runs consumers. `make vessel` exercises the Ny wrappers
  inside an isolated OS image. `make verify-package` checks reproducibility
  and a fresh offline install. Commands are in [contributing.md](contributing.md).

## Remaining work

The kit passes against a clean SDK at NIL Framework revision `167ae3a`.
The OS pins a different runtime, built with uncommitted inputs. Replacing
and qualifying that pin is separate work in the OS repository.

The next native milestone is an independently admitted application with
a supported host, outside the fixed Ny vessel test sequence. Add transport
for sessions, documents and semantic surfaces only with end-to-end
proofs. Test C inside a native vessel before claiming a C boot path.

A metadata close and C callback release do not unload executable code.
Dynamic loading, executable lifetime and kernel revocation need explicit
OS contracts. The pending repository category rename remains a separate
cross-repository operation.
