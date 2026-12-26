<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0002 · Separate package declarations, layouts and authority

Accepted for the hosted kit preview on 2026-12-25. The OS application ABI
and the system-wide settings service remain open decisions.

## Basis

Lambda's LAM-0004 and LAM-0011 describe the package and its independently
usable blocks. Its module, composition, permission and storage specifications
define the intended semantics. The prototype Reactor groups discovery and
layouts under a single entry. The Ny Lambda host represents modules,
exposures and ports separately. The exposed card catalogue is a subset of
the package. A useful headless verb can have no card at all.

## Decision

Version the portable declaration independently from kernel calls, executable
images and SDK releases. Keep descriptions, typed inputs and requested
capabilities available to every caller. Ask the host for a context and an
instance when planning a verb. A package can ship layouts. Personal layouts,
live connection policy and identity remain with the host.

The preview represents one tile per layout and one content type per port.
It rejects unsupported fields, including executable paths and claims of
granted rights. More expressive graphs, converter negotiation, choices,
references, defaults, knowledge bundles, hot reload and a stable binary
dispatch interface require further contract work.

Use `anomalous.settings` as a descriptive kit name while the OS service
has no ratified name or transport. The host shares one bounded model for
cooperating clients. It resolves an exact package, module, context and
property tuple. Each record has a label, fixed type and version. No lookup
inherits policy through a path. The model deliberately keeps short-lived
instance IDs out of preference keys. Separate placement preferences can
use separate host contexts. A personal preference must never be exported
as part of a shareable layout by default.

The tagged item pool, package catalogue, configuration and ordered journal
serve different queries. A save receipt for a single document gives no
authority to update registry entries. The original example used memory only. [ADR 0004](0004-hosted-settings.md)
adds the optional Linux snapshot. Its local session checks assume all clients are trusted.

## Qualification

- `make check` runs the public Ny and Matrix examples, validates declarations
  and checks argument types, cross-package compatibility, context separation,
  stale writes and revoked handles.
- `make lambda` uses the upstream manifest, catalogue and lattice code.
  Lambda at `e59f51e` was exercised on the pinned kit interpreter and as a
  Linux host executable using the Oculus SDK at `68c2b8e`. The pinned
  `167ae3a` assembler cannot lower arrays of NILData records.
- The normal Anomalous image at `9012c31` excludes the feature-test probes.
  The control, rite and circle smoke tests boot their own profiles. Their
  results do not qualify general application launch.

## Production acceptance

Run a separately built package through normal boot and the normal launcher.
Bind its verified image to a principal, an isolated circle and the smallest
authorized grants. Check expose, emit, connect, use and act on actual
transactions, including unauthenticated and unattended callers. Require
explicit user control over grants and revocation. Demonstrate that wrong
purpose leaves input unconsumed and stale handles fail after restart.

A settings service must resolve identity from a trusted channel, authorize
each operation, preserve labels and version checks across recovery and
record both grants and refusals without exposing private values. Verify
durability and interruption handling with the real service. The kit can
only advertise those guarantees once an external consumer exercises them.
