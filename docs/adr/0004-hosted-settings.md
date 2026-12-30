<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0004 · Recover scoped settings on a trusted Linux host

Accepted for the hosted preview on 2026-12-25.

## Context

A person can use the same package in different workspaces or profiles.
The package supplies layouts. The host owns the choice of layout, the
context and the live desk. Reopening the host should preserve the choice
without resurrecting a binding or modifying the package.

## Decision

Keep the in-memory API and add an explicit persistent open. Hold one
exclusive advisory lock for the lifetime of an open store. Use NIL's
bounded regular-file reader and durable byte publication in an existing
private directory. The host supplies this location and keeps its ancestry
and the lock file stable. Scope values never participate in paths.

Prepare each update in a separate candidate, check the current file against
the last accepted digest, then publish before returning success. After a
storage change or uncertain publication, refuse further use until the
host closes and reopens the store. Never substitute an empty store for
a failed read. Exclusive creation cannot overwrite an existing entry.

## Snapshot

This is a private adapter format. The byte sequence begins with ASCII
`ADKS1` and one unsigned byte holding a count from zero to 64. Each row
contains eight fields in this order.

1. Package ID, module ID, context ID and property name.
2. Label, positive record version, kind and value.

Each field starts with an unsigned little-endian 16-bit byte length. The
payload follows immediately. Versions and integer values use canonical
signed decimal spelling. Booleans use `true` or `false`. Text preserves
its bytes, including embedded NULs. A final 64 lowercase hexadecimal
characters encode the SHA-256 digest of all preceding bytes. No padding
or trailing data is accepted.

Before serving a binding, check the size, version, checksum, count, field
bounds, identifiers, canonical scalar forms and key uniqueness. Enforce
the same per-value limits on disk as in memory. The 256 KiB read ceiling
bounds work before parsing. The snapshot never stores a session, lock
token, access mode, executing instance or grant.

## Portable profile added on 2026-12-27

The original decoder converted the entire binary snapshot to text.
Native NIL rejects zero bytes, including the count in an empty ADKS1
snapshot. Even a store containing only integers could stop the host.
The decoder now keeps the count, field lengths and checksum comparison
in bytes and converts only bounded fields after validation.

`open_portable_settings` checks for embedded NUL before conversion.
It also refuses writes containing NUL in interpreter text. This preserves
the same on-disk format and avoids truncation. The interpreter retains its
original `open_persistent_settings` entry point for byte-exact values.
Use the portable entry point for native workers.
[Cross-runtime tests](../../code/tests/portable_settings.sh) compare both
directions of exchange, including an unchanged legacy store after refusal.

## Consequences

[ADR 0006](0006-application-properties.md) adds exact-property bindings
and checks storage before serving a durable read or preflighting an
associated object. Existing snapshots remain compatible.

The host synchronizes a complete snapshot for each successful update.
This suits a small set of preferences and costs more per write than a
journal. The tradeoff keeps recovery independent of replay and compaction.
The [restart tests](../../code/tests/persistence.sh) and
[external workbench](../../code/tests/workbench.sh) exercise separate
processes and profile isolation. These tests cover normal Linux operations.
They do not simulate power loss or qualify a filesystem or storage device.

The checksum cannot authenticate a writer or detect rollback across
restarts. An independently authorized object service should hold large
layouts. The host must verify an opaque reference when resolving it. The
native store, authenticated identities, revocation and durable audit still
require an OS service and a separate decision.
