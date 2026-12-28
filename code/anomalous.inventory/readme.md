<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Keep an installed application inventory

A trusted Linux host can remember which builds a desk may use. A Fission
update can keep the same public version and declaration while replacing the
code behind its status card. The host reviews that change as a new installation.
Publishing the update retires old menus and pending requests.

```sh
./dimension stage build/inventory-include anomalous.inventory
make inventory
```

See the [Fission host example](../examples/fission_inventory.ny) and
[measurement script](../tests/fission_inventory.sh) for a complete round trip.
The example simulates an independent approval and never starts a guest.

## Open a scope

Use one serialized owner per inventory. Supply an absolute path to an
existing private directory (0700) under trusted parents. Keep the directory
and lock file in place. Give each distinct set of visible installations
its own scope and directory. Authenticate the requester and enforce
visibility before showing any metadata.

1. Call `open_inventory(directory, scope_id, true)` once to create an empty
   revision 0. Pass `false` for later opens. Continue only when
   `opened.status == "ok"`. Keep `opened.host` inside the host process.
2. `inspect_inventory(host)` returns a detached snapshot with scope, revision,
   digest and ordered entries. Opening alone leaves all actions inactive.
3. Call `close_inventory(host)` on every exit and check the result. Close
   retires the catalogue and releases the exclusive lock. Investigate
   missing or damaged state. Never retry a failed reopen as a new installation.

After closing, use `./dimension inventory DIRECTORY SCOPE_ID` for offline
inspection. It locks an existing inventory, prints tab-separated metadata
and exits without activating or updating anything. The first row contains
`inventory`, scope, revision and digest. Each `package` row follows the
field order below, with the declaration digest in the last column.

## Publish a reviewed change

Resolve each object through a trusted store. Verify its provenance, content
and association with the declaration. Hold an immutable reference through
each operation. Construct an `inventory_edition` from those observations.

| Field | Host input |
| --- | --- |
| `package_id` | Qualified ID matching the application declaration |
| `package_version` | Matching nonblank version, up to 512 bytes without ASCII control characters |
| `store_id`, `object_id` | Opaque identifiers for a single object in a store |
| `object_version` | Positive integer advanced when the object's contents change |
| `artifact_sha256` | Lowercase SHA-256 of the executable artifact under the host's measurement rules |
| `declaration` | Exact application declaration, up to 65,536 bytes |

Scope, package, store and object IDs use at most 64 bytes. Each dot-separated
part starts with a lowercase ASCII letter and continues with lowercase
letters, digits, underscores or hyphens. Package IDs require a dot.

1. Call `plan_inventory(host, revision, editions)` with the **complete**
   ordered set. Review the proposed snapshot under host policy. Its digest
   identifies the transition from this specific prior snapshot. A digest
   alone cannot authorize anything.
2. After independent approval, verify the objects again. Pass the approved
   digest and fresh measurements to
   `activate_inventory(host, revision, approved_digest, editions)`.
   A stale revision, altered row, new order or changed declaration requires
   fresh review. A rejected proposal leaves the current menu intact.
3. On success the returned revision and new menu belong to the published
   snapshot. Omit a package to withdraw it. Approve an empty set to withdraw
   everything. A write reported as `uncertain` retires the handle. Close,
   reopen and reconcile with the store and approved state before proceeding.

## Restore and use the installation

After restart, authenticate the saved state against the host's records,
check current policy and measure every object again. Pass the full ordered
set to `restore_inventory(host, editions)`. Any restore attempt retires
the previous verification, even when the same bytes are accepted. A failed
restore leaves no live menu. A successful restore never carries over grants.

Use `inventory_palette(host, target)` with [Reactor](../anomalous.reactor/readme.md).
Show detached rows only. Recheck the selected installation with
`inventory_package(host, current)` and the live destination immediately
before `resolve_placement` or the Lambda bridge, in one host transaction.
A mismatch retires all menus. Headless modules add no placement rows.

For a person or assistant, follow the [admission rules](../anomalous.admission/readme.md)
with the inventory wrappers. Keep the provider's opaque generation
independent of both package version and inventory revision.

1. Call `start_inventory_session(host, current, subject, generation, tag)`
   with the authenticated subject, live provider binding and fresh tag.
2. After a separate decision, use `issue_inventory_admission` and
   `consume_inventory_admission`. Supply a fresh `current` observation at
   each call. Dispatch only on a successful consume in the same transaction.
3. Use `check_inventory_receipt` to check the last recorded decision.
   A receipt cannot authorize another operation. Call
   `revoke_inventory_session` on disconnect, withdrawal or policy change.

Keep the session, its nested binding, requests and catalogue private.
The wrappers check installation lifetime at use. Passing the nested
binding directly to another API skips that check. Revoke independent
property, wiring and provider sessions when their installations change.

## Limits

Up to 32 applications and 512 placement commands share one snapshot.
The host owns the trusted object store, caller authentication, approval
record, rollback protection and launch policy. The kit persists references
and checksums only. It cannot establish publisher identity, defend against
replacement of the entire directory or stop a running worker.
See [ADR 0009](../../docs/adr/0009-application-inventory.md) for storage
and recovery details.
