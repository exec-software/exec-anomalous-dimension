<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0097 · Keep permission navigation separate from human decisions

Accepted for the hosted preview on 2027-01-01.

## Problem

The desktop needs one place to inspect requests and grants for agents,
workflow actions, data access and settings. A link can outlive the request
it describes. A workflow or guide can also open the same inlay a person
uses. Treating a selection as an approval would confuse navigation with
authority. Exposing the issuer's grant object would pass more than the
screen needs.

## Decision

Expose [anomalous.permissions](../../code/anomalous.permissions/readme.md)
as a read-only Ny and Matrix projection of one authorized ledger revision.
Keep its view inside the trusted host. Bind the audience, login, session
generation and ledger revision together. Copy input records and return
detached output on each read. Use exclusive expiry, retire all aliases
on clock reversal and withhold the entire projection on malformed input.
Check uniqueness across expired and live IDs. Reject control characters
and directional overrides in literal display fields.

A pending request links only to human review. A grant links only to a
revocation review. No route performs the operation. The host must compare
the selected stamp and live stamp before routing, then authenticate the
person and reopen the exact current record before any separate decision.
The ledger owner changes state and invalidates the previous revision.
Navigation and stored preferences cannot supply a decision. There is no
execution, issuance, background approval or automatic revocation endpoint.

## Tradeoffs

The bounded snapshot costs a copy and requires refresh on change. It avoids
a second authority store or translation of several services' enforcement
semantics into UI roles. Expiry and monotonic checks do not detect an
omitted ledger update. The host must serialize refresh, enforce visibility,
provide safe labels and trusted time, and withdraw stale controls. A
trusted host can modify Ny class fields. Keep untrusted code outside it.

## Verification

Run `make permissions` and repeat with `DIMENSION_PERMISSIONS_NATIVE=1`.
Check that invalid input produces no partial rows, returned rows cannot
change the retained state, and mismatched sessions, revisions, expired
records and incorrect destinations cannot resolve. Exercise clock reversal
and alias retirement. The two language fixtures and example are staged
from the same package that callers import.
