<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0010 · Start one host-approved web navigation

Accepted for the Linux HTML control on 2026-12-27.

## Context

Photon needs to open an address entered by a person. An embedded
application such as Antimatter uses a verified loopback server and
expects to stay on its own document. The underlying WebView can report a
link, a new window request or a redirect while a host operation is pending.
Treating those events as permission to navigate would change the behavior
of every embedded client.

## Decision

Add `load_web(view, address)` to [anomalous.html](../../code/anomalous.html/readme.md).
Require an explicit HTTP or HTTPS scheme and normalize only its ASCII case.
Keep `load_local` for the separate numeric loopback and route contract.
Both calls reuse the same UI thread, provider window, pending document
slot and operation completion checks. A synchronous refusal leaves the
slot untouched. A successful start returns the operation ID. Poll for the
matching completion or failure.

Keep `NavigationRequested` visible to the host. Never turn this event
or a page message into a load. For a cancelled redirect, wait for the
original operation to finish and check the destination independently
before making another call. An application can decline all requests.

## Tradeoffs

The control shares the provider's URI, TLS and cancellation behavior.
A successful start does not promise a reachable site or a trusted page.
The browser application owns address-bar interpretation, destination
policy, history and any decision to cross origins. Embedded clients
continue to own local server identity and lifetime. This interface does
not filter subresources or sandbox scripts. A page cannot use it to
grant itself a native operation.

Keep the source preview outside the pinned core catalog. The host needs
the external WebKitGTK provider and compatible NIL and nil-web sources.
This decision introduces no new guest ABI, OS service or runtime pin.

## Verification

Run `make html` with the [host prerequisites](../../code/anomalous.html/readme.md#build-and-verify).
The [fixture](../../code/anomalous.html/tests/loopback.py) counts HTTP
requests on the loopback interface. A cancelled redirect, a separate
loopback load and an explicit follow must arrive in order. A clicked
link in a mounted view must produce a request event without a fetch.
The VM and native tests also check operation identity, preservation of
the previous DOM on immediate refusal, overlap, parent destruction and
close during a load.

The HTTPS fixture observes a TLS handshake using a temporary self-signed
certificate. WebKit must report failure without sending an HTTP request,
and the same view must accept another document. This test leaves the
machine's trust store unchanged. Successful public HTTPS browsing is
outside the scope of this offline fixture.
