<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Approve a Covenant package operation

A trusted host can let a person or agent check one package environment.
Switching to an update or rolling back requires a separate decision for
the exact plan and a person present at dispatch. This module issues and
consumes in-process approvals. Covenant owns the package transaction.

## Build and check

Run from the kit root with `NIL_SDK` set to a hosted SDK.

```sh
make covenant
./dimension reactor code/tests/covenant.nildata
./dimension stage build/covenant-includes anomalous.covenant
```

Use a fresh staging directory. The kit includes [admission](../anomalous.admission/readme.md),
application and warrant. Set `COVENANT_ROOT` to a provider checkout to test
its `code/covenant.nildata` declaration. The tests never start the provider.

## Bind the environment

Authenticate the caller and pin the provider independently. Derive an
`admission_subject` from the current principal, login, person or agent,
context and instance. Set `target_id` to a stable, opaque environment ID
and `target_generation` to the positive current generation. Never accept
these values, host approval, clock or attendance from request arguments.
Provisioning a first generation needs a separate operator action.

The [declaration](../tests/covenant.nildata) describes
`org.anomalous.covenant` at `v1-rc.1`. Its headless module
`org.anomalous.covenant.environment` offers three verbs with string results.

| Verb | Required capability | Argument | Person present |
| --- | --- | --- | --- |
| `check` | `covenant.environment.check` | None | Optional |
| `update` | `covenant.environment.update` | `plan_digest` | Required |
| `rollback` | `covenant.environment.rollback` | `plan_digest` | Required |

1. After independent authorization, call
   `covenant_check_issue(source, subject, approved, now, expires)`.
   Check `result.verdict.allowed` and retain `result.grant` privately.
   Call `covenant_check_consume(grant, source, subject, now, attended)`
   with current host inputs. An allowed verdict permits only a local
   read. Downloading, staging or activating packages needs separate policy.
2. Review the provider's complete transition. Supply its SHA-256 as
   `plan_digest`, exactly 64 lowercase hexadecimal characters. It must
   identify the action, current environment and generation, selected
   components, target contents and relevant policy. A single component
   hash or a public version cannot identify a complete plan.
3. After independent approval call
   `covenant_update_issue(source, subject, plan_digest, approved, now, expires)`
   or `covenant_rollback_issue(source, subject, plan_digest, approved, now, expires)`.
   Check `result.verdict.allowed`. In the same serialized owner, recheck
   the provider, subject, policy and attendance, and recompute the plan
   against live state under the provider's transaction lock.
4. Call the matching `covenant_update_consume(grant, source, subject, plan_digest, now, attended)`
   or `covenant_rollback_consume(grant, source, subject, plan_digest, now, attended)`.
   Dispatch the exact operation immediately only if the returned verdict
   is allowed. The provider must retain the lock, verify packages and
   required rights and enforce the expected generation through activation.
   On rollback assign a new generation even when reusing previous bytes.

Use monotonic ticks in one unit. The approval window includes the issue
tick and excludes expiry. Every consume attempt spends all aliases, even
on refusal. Call `revoke_admission(grant)` on cancellation, disconnect,
or a change of policy or target. Require a new decision on retry.

See [ADR 0017](../../docs/adr/0017-covenant-approval.md) and the
[Ny](../tests/covenant.ny) and [Matrix](../tests/covenant.matrix) consumers.
The host must verify provenance, ensure the plan still applies and obtain
platform authority. A digest or an allowed verdict cannot supply any
of those guarantees.
