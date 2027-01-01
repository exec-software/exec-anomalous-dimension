<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Permissions hub

A trusted host can show pending requests and current grants in the same
inlay. A person can select a row to open a separate human review surface.
The hub cannot issue, consume or revoke an authorization.

## Build a view

The [Ny example](../examples/permissions.ny) starts with a filtered record.
Follow these rules in a live host.

1. Authenticate the viewer and read a consistent revision of the host
   ledger. Select only records the viewer may inspect. Derive the subject,
   purpose, resource and scope from trusted, displayable metadata. Never
   project tokens, executable strings, private paths or raw argument values.
2. Assign a `permission_stamp` with the viewer's opaque `audience_id`,
   `session_id`, a positive nonreused session generation and a nonnegative
   ledger revision. Advance the revision on any change in authority,
   visibility, identity, scope, label, lifetime or record state.
3. Call `project_permissions(stamp, now, records)`. Check for status
   `ready` before keeping the resulting view inside the host. Serialize
   access with ledger updates. On failure discard the previous screen and
   retire its view. Never cache a previously displayed grant as policy.
4. Call `permission_rows(view, current, now)` with the authoritative stamp
   and current monotonic time at every refresh. The resulting records are
   detached. Remove expired rows and close the view on any error. Schedule
   a refresh at the next expiry and retire on disconnect or replacement.

The caller supplies at most 128 records in display order. Each has a unique
opaque `id`, a `domain` of `agent`, `workflow`, `data` or `settings`, and a
`state` of `pending` or `granted`. The four required display fields are
single-line, nonblank UTF-8 strings of up to 256 bytes. Escape them as
literal text in the renderer. IDs use 1–128 ASCII letters or digits and can
include a dot, colon, underscore or hyphen after the first character.

Use one monotonic time base for `issued`, `expires` and `now`. A live
record satisfies `0 <= issued <= now < expires`. No future issuance,
unbounded sentinel or automatic renewal is inferred. Give a long-lived
grant a bounded projection lifetime and refresh from the ledger. Valid
expired records are omitted. A clock reversal retires the view.

## Open a trusted destination

Keep the stamp captured with the selection. Under the ledger lock compare
it with the authoritative stamp, discard stale selections and call
`resolve_permission_link(view, current, now, id, destination)`. Use
`review` for a pending request and `revoke` for an active grant. The
returned ID, destination, generation and revision are navigation metadata.
Never accept a supplied link as proof of a click or a policy decision.

The separate destination must authenticate the human, re-read that exact
record in the same audience and session and recheck policy, status,
revision, resource and expiry. Show the full consequences before a separate
explicit decision. A guide step, workflow request, agent suggestion,
saved setting or navigation event cannot supply that decision.
Use the owning service to change authority, invalidate the old projection
and refresh from the result. For the hosted application contract see
[admission](../anomalous.admission/readme.md).

## Check

Run `make permissions` or `DIMENSION_PERMISSIONS_NATIVE=1 make permissions`
with a matched Linux LLVM SDK. See [ADR 0097](../../docs/adr/0097-permissions-hub.md).
