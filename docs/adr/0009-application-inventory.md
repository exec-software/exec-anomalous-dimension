<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0009 · Remember installed editions and recheck them before use

Accepted for the hosted preview on 2026-12-27.

## Context

A package groups modules, cards, views and headless actions. Its ID and
public version can survive a rebuild. A [Reactor](0016-reactor-placement.md)
menu and an [approval](0005-hosted-approval.md) both depend on the exact
edition the host reviewed. Preferences have a different lifetime and
separate [storage](0004-hosted-settings.md).

## Decision

Publish one bounded, ordered [inventory](../../code/anomalous.inventory/readme.md)
per host visibility scope. Keep artifact bytes in the host's object store.
Check the full set of application declarations before publication, including
module collisions across headless and visible packages. Reject duplicate
store/object pairs. While an object remains in the set, its version may
advance but may never decrease or identify different contents at the same
version. After removal, the store owns version history.

Keep a stable exclusive lock and compare the prior snapshot before writing.
Bind approval to the scope, next revision, previous digest and complete
ordered set. Build a replacement catalogue privately and expose it only
after a successful durable write. Invalid proposals leave the previous
catalogue alone. Loss of the lock, changed storage or uncertain publication
retires the live handle. Close and reconcile before recovery.

Persist no live handles. A reopen supplies metadata only. Rebuild the menu
after the host reauthenticates the snapshot and verifies every object.
Retire the catalogue on every restore attempt. Bind installation-aware
admission to that particular in-memory verification so a restore of the
same bytes cannot revive an approval. Keep the provider generation and
person or agent identity separate from that verification.

## Storage

The private directory contains a 0600 lock file named `inventory.lock`
and a 0600 snapshot named `inventory.bin`. The reader accepts at most
32 KiB. Fields use tabs and rows use LF. The first row holds `ADKI1`,
scope, decimal revision and the previous digest. Revision zero contains
no entries and uses `root` as its parent. Each entry holds the package ID,
public version, store ID, object ID, decimal object version, artifact
digest and declaration digest. Integers use canonical decimal notation.
The final row contains the lowercase SHA-256 of all preceding rows joined
by LF, excluding the LF before the checksum. There is no trailing LF.

The checksum detects damage. Retain trusted approval and rollback records
outside this file. Never infer authority from a checksum or accept an
installer path from an application. Use a stable, private directory and
serialize installation changes, policy changes and dispatch in the host.

## Verification and remaining platform work

`make inventory` checks a staged consumer across processes, including a
same-version replacement, withdrawal, offline inspection, damaged records,
locking and revocation. The [integration checks](../integrations.md#installed-applications)
exercise a packaged Fission prefix and the Anomalous program inspector.

The SDK supplies a Linux host library. The platform still owns installer
transactions, authenticated publication, a system-wide service, kernel
launch, worker lifetime and revocation across service boundaries.
