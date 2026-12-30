<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0050 · Read network observations under separate host permissions

Accepted for the hosted preview on 2026-12-29.

## Context

Anomalous reports device retention, the initial IPv4 exchange and its
inbound policy on the serial console. A settings card or assistant should
be able to explain what the host saw without receiving the entire console.
The [policy](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0353-rules-an-order-and-a-default.md)
is ordered and independent of protocol support. The
[operator shell](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0354-a-surface-for-the-policy.md)
can change rules. Its [flat event format](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0355-the-rules-as-data.md)
has no application channel or per-rule request identity.

## Decision

Add [anomalous.network](../../code/anomalous.network/readme.md) to the
hosted catalog. Decode complete schema 1 observations and return detached
records. Require an explicit choice of opening policy or shell response.
Preserve null selectors, numeric zero, first-match order and the reported
default. A valid refusal is useful information. Malformed or incomplete
input returns an error without a partial view.

Use three one-use admission rules for local device, address and firewall
reads. Scope the subject to the authenticated session, placement, source
and observation generation. Keep the serial stream, provider and grant
inside the host. Only a host can establish provenance and choose the
fields appropriate to a particular caller. Keep the sample declaration
outside the set of installed services.

## Tradeoffs

The strict decoder can reject future schema extensions until checked.
A contiguous capture can still be stale. The reader cannot detect a host
mixing two otherwise identical batches. In particular, the current shell
reads the rules and default separately and can return fallback values on
contention. A live provider needs a coherent versioned read, an explicit
unavailable result and revocation tied to the session. Policy writes
would additionally need independent attended approval for a reviewed
change and a check against the current generation at commit.

Transport belongs to a separate service. Photon's proposed contract needs
a revocable grant scoped to one address and one explicit request, checked
response byte limits, a deadline and cancellation. Photon retains redirect
decisions and history. Neither a reading nor a WebView navigation grants
that service. No application socket, HTTP request or firewall mutation
is declared by this change.

## Verification

Run `make network` and `make kit`. The first stages Ny and Matrix consumers
against the same kit. It compares retained and absent devices, checks the
two opening rules by value, and exercises refusals, mixed observations,
zero selectors, count limits, permission mismatch, expiry and replay.
The second checks catalog reach and refuses a freestanding build.
Use `DIMENSION_NETWORK_NATIVE=1` to compare the strict VM with LLVM native.
Set `DIMENSION_NETWORK_IMAGE` as described in the module guide to collect
fresh evidence without changing firewall policy. Repeat from the source
archive to verify the fixtures and transitive dependencies ship together.
