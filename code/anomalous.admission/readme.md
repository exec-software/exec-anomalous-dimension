<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.admission

Use this module **inside a trusted, serialized host**. One decision covers
one action. A host can approve a read of one guest's status without giving
the same caller control of that guest. The program and assistant can
discover identical verbs while receiving different decisions.

When a host tracks [installed editions](../anomalous.inventory/readme.md),
use the inventory wrappers throughout issue, consume and receipt checks.
They also check whether the verified installation is still current.

## Start with Fission

From the kit root, point `FISSION_ROOT` at a trusted checkout.

```sh
make admission
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission
./dimension stage build/provider-includes anomalous.admission
```

The stage destination must be new. Both `build` and `stage` include
`anomalous.application` and `anomalous.warrant` automatically. The
[Ny example](../examples/fission.ny) distinguishes Fission's public build
summary from the state of a selected guest. The
[Matrix example](../tests/admission.matrix) approves one Studio export
and refuses replay.

## Host sequence

1. Authenticate the caller and select a trusted package edition and target.
   Derive an `admission_subject` from the live principal, session, actor,
   context, instance, target ID and positive generation. Accept person and
   agent identities only. Use stable opaque identifiers. Renew the session
   on sign-in and advance the target generation before reusing an ID.
2. Resolve the requested operation in an independent host allowlist.
   An `admission_rule` pins the package ID, version, module, verb, exact
   capability set, result type and consequence. Obtain a decision from
   policy or a trusted person for the exact target, arguments and effect.
   Never turn package requirements into an automatic approval.
3. After approval call `issue_admission(source, subject, rule, arguments, now, expires)`.
   Supply the exact declaration text, a NILData argument object and monotonic
   ticks in the same unit. The validity interval includes `now` and excludes
   `expires`. On failure the returned grant is closed. Read the reason from
   `result.verdict.because`. Success here only prepares a use.
4. Keep `result.grant` private. Resolve the live caller, target, declaration
   and attendance again. Call
   `consume_admission(grant, source, subject, module_id, verb_id, arguments, now, attended)`.
   Any attempt closes every alias. Only an allowed verdict at this step
   permits the host to dispatch its preselected operation immediately. Keep
   policy checks, this call and dispatch under the same serialized owner.
   Never queue an allowed verdict as a credential.
5. Call `revoke_admission(grant)` when policy changes, a session ends, a
   target changes, or a decision is cancelled. The first close of a live
   grant returns true. Further closes return false. After a failed provider
   action obtain a new decision before retrying.

## Bind a session and check a receipt

Use this alternative when the host tracks a person or agent across actions.
The [test controller](../tests/fission_live.ny) shows the complete sequence.

1. Call `start_admission_session(subject, generation, tag)` inside the host.
   Allocate one binding per authenticated caller, placement and target.
   The provider supplies a fresh, private, opaque generation for every
   incarnation of the resource in addition to the subject's numeric revision.
   Supply an independent, opaque public tag unique across bindings, including
   restarts. Never derive it from private data. Both strings use 1–128 ASCII
   letters, digits, dots, underscores, colons or dashes, starting with a
   letter or digit. The generation and tag must differ from each other.
   Neither may equal the principal, session, context, instance or target ID,
   or the decimal text of the target revision. Invalid bindings are closed.
   The host remains responsible for independent allocation and uniqueness.
2. After authorization, call
   `issue_session_admission(session, source, rule, arguments, now, expires)`.
   Keep the returned request private. Check its verdict. Every issue attempt
   replaces the previous pending use and forgets the last receipt, even if
   the new issue fails. Sequence numbers never wrap.
3. Resolve the current provider generation, subject, declaration, arguments,
   time and attendance in the dispatch turn. Call
   `consume_session_admission(session, request, generation, source, subject, module_id, verb_id, arguments, now, attended)`.
   Only the immediate result's `allowed` bit can trigger the preselected
   operation. A generation change closes the session. Stale or foreign
   references never spend a newer request. A matching attempt consumes its
   approval even when denied.
4. The receipt contains only the public tag, sequence and decision. Sequence
   zero is an unrecorded refusal. Inside the trusted host,
   `check_admission_receipt(session, receipt)` compares the last recorded
   decision, including a denial. Authenticate and authorize any reader of
   that decision separately. Verification conveys no right to dispatch and
   says nothing about the provider outcome. Receipts are neither signed nor
   durable. Do not accept session objects or requests from clients.
5. Call `revoke_admission_session(session)` on disconnect, sign-out,
   cancellation, policy change or replacement. This closes all aliases and
   invalidates the outstanding request and receipt. Start a fresh binding
   after reauthentication.

## Check a session without spending an approval

`admission_session_current(session, generation, subject)` checks the live
host binding. A different provider generation closes the session.
A subject mismatch returns false. A match grants no right by itself.
[Application properties](../anomalous.properties/readme.md) use this
check before each read or edit, with independent property policy.

## Limits

The host must pin executable identity separately, verify any destination or
media binding, and invalidate pending grants on changes. Changing declaration
text even without a version change invalidates the approval. Arguments must
match the declaration and have the same JSON encoding on both calls.
Reordering fields can cause a refusal. An operation requiring a live port
is refused by this API. [Wiring](../anomalous.wiring/readme.md) separately
supports delivering a typed value to a card. A bond never unlocks a verb.

A Ny class shares state across references in one process. It cannot isolate
untrusted code in that process. The caller must never be able to manufacture
a policy, call the issuer, inspect a grant, alter host time or assert attendance.
The kit supplies no proof of identity, user interface, durable audit, VM
provider or translation to OS rights. See the [decision record](../../docs/adr/0005-hosted-approval.md).
