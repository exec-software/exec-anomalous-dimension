<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.cleanup

A trusted host authorizes a storage preview and an attended cleanup separately.

Use this Ny module inside one serialized host for a person or an explicit
request to Atoma. The [Cleanup service](https://github.com/exec-software/exec-anomalous-vessels-cleanup)
owns the storage plan and its effects.

## Inspect and test

Run from the kit root with `NIL_SDK` set to a hosted SDK.

```sh
make cleanup
export CLEANUP_ROOT=/path/to/exec-anomalous-vessels-cleanup
./dimension reactor "$CLEANUP_ROOT/code/cleanup.nildata" storage
make cleanup
./dimension stage build/cleanup-includes anomalous.cleanup
```

The first check uses the kit's fixture. The second runs the same checks
against the checkout's declaration. Neither runs a provider. Staging
includes [admission](../anomalous.admission/readme.md), application and
warrant. Supply a fresh destination each time.

## Authorize an operation

Use the exact `org.anomalous.cleanup` declaration for `v1-rc.1`. Its
`org.anomalous.cleanup.storage` module exposes two verbs with string results.

| Verb | Host policy | Typed argument |
| --- | --- | --- |
| `preview` | `cleanup.storage.preview` | Pass `include_trash` as `false` unless the user explicitly opts in. |
| `apply` | `cleanup.storage.apply` | `ticket` identifies the exact preview the person reviewed. |

1. Authenticate the caller and resolve the current storage target. Derive
   an `admission_subject` with a fresh session, the actual person or agent
   actor, placement and target generation. Pin the provider executable
   independently of its declaration. Resolve authorization for this exact
   operation and selection. Never take `approved` from request arguments.
2. Call `cleanup_preview_issue(source, subject, include_trash, approved, now, expires)`.
   Check `result.verdict.allowed`. Keep `result.grant` private and call
   `cleanup_preview_consume(grant, source, subject, include_trash, now, attended)`
   with freshly resolved host state. Only an allowed verdict permits the
   immediate local preview. Limit it to aggregate totals and an opaque ticket.
3. Have the provider retain the precise candidate set and generations,
   trash choice and owner behind a fresh, expiring ticket. Use 1–128 ASCII
   characters beginning with a letter or digit, followed by letters,
   digits, `.`, `_`, `:` or `-`. Resolve that same live preview before
   asking for a second, independent decision.
4. Call `cleanup_apply_issue(source, subject, ticket, approved, now, expires)`
   and check its verdict. Then call
   `cleanup_apply_consume(grant, source, subject, ticket, now, attended)`.
   If allowed, dispatch under the same serialized owner. The provider
   must spend the ticket once, recheck ownership, generation and retention
   constraints at the point of use, and report only verified effects.

Use monotonic ticks in a single unit. A grant is valid from issue until
just before expiry. Every consumption attempt spends it, even after a
mismatch. Call `revoke_admission(grant)` on cancellation or a change of
policy, session or target. Never reuse an earlier verdict.

## Limits

This module supplies no authentication, file access, ticket store,
scheduler or live Atoma transport. An approved local preview may run
unattended. Applying a plan always requires a person present. Background
maintenance needs its own policy. See [ADR 0013](../../docs/adr/0013-cleanup-approval.md)
and the [host checks](../tests/cleanup.ny).
