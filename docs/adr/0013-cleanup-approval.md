<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0013 · Authorize a storage preview and its application separately

Accepted for the hosted preview on 2026-12-27.

## Context

A person can ask Atoma how much space they could free. That question
must leave files intact. A new inventory can contain different objects,
and an agent can outlive a sign-in or a storage generation.

## Decision

Publish [anomalous.cleanup](../../code/anomalous.cleanup/readme.md) as
a hosted Ny dimension over [one-use admission](0005-hosted-approval.md).
Pin the package edition, module, operations, argument shapes, result
type and distinct capabilities in host code. Use the same API for
people and agents. The host supplies the explicit approval, authenticated
subject, monotonic ticks and current attendance.

Treat a local summary as a reversible presentation action. Only its
boolean scope travels in the preview request. The provider keeps the
candidate set, owner, generations, expiry and trash choice behind a
single-use reference. Applying that exact reference needs an independent
destructive approval and a person present. Reject a changed ticket,
declaration, actor, session or target. Spend grants even on failure.

## Alternatives and consequences

A combined scan and apply would let the candidate set change after
review. Passing file paths to an assistant would expose private names
and invite the host to resolve stale targets. A ticket keeps the request
small but requires provider state. The host must retire obsolete tickets
and grants, and the provider must revalidate each effect. No hosted
verdict proves reclamation. A scheduled service requires separate policy.

## Verification and limits

Run `make cleanup` and repeat with `CLEANUP_ROOT` pointing to the
[service repository](https://github.com/exec-software/exec-anomalous-vessels-cleanup).
The staged Ny client exercises both verbs, independent decisions, trash
selection, ticket substitution, actor and generation changes, expiry,
revocation, attendance, replay and contract drift in the strict VM.
`./dimension check` compares public functions with the reach manifest.
The kit checks do not dispatch to Atoma, run a scheduler or modify storage.
