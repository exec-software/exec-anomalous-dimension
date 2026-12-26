<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.wiring

Use this dimension inside a **trusted, serialized Ny host**. A bond lets
one output deliver one type of value to one input for one approved purpose.
The host authenticates the person, verifies the application images and
authorizes the flow. Keep the policy, sessions, bond and fresh lookups
private. A Ny class can be inspected and changed by code in the same process.

## Run a connection

```sh
make wiring
./dimension stage build/wire-includes anomalous.wiring
LAMBDA_ROOT=/path/to/exec-lambda DIMENSION_CONSUMERS=1 ./code/tests/wiring.sh
```

The [Studio test](../tests/wiring.ny) sends a draft to Preview. The
[Monitor example](../examples/monitor_wire.ny) reads two real declarations
and uses synthetic host state. CPU and Memory both offer a port called
`usage`. Only the approved CPU atom can send to the chosen Peak card.
An existing desk, a matching name or a compatible media type cannot
provide the missing `system.metrics.read` approval.

## Host sequence

1. Resolve both placements on the active desk. Use an independent
   [admission session](../anomalous.admission/readme.md#bind-a-session-and-check-a-receipt)
   for each endpoint. Use the desk ID as `context_id`, the atom ID as
   `instance_id` and its card ID as `target_id`. Both endpoints must
   belong to the same person and login. Allocate distinct opaque
   generations and public tags. Advance the target generation before
   reusing an ID. Use a dedicated output session to shut down every bond
   from that output together.
2. Obtain attended consent for this exact pair. Supply a host-selected
   `bond_rule` containing the expected package ID and version, module,
   port and complete approved module capability set on each side. Include
   the content type, host classification, approved purpose and consequence
   of use. Never copy capability requests into a grant. Both label and
   purpose must be nonblank and at most 128 bytes.
3. Resolve each `live_port` from the host's current subject, generation and
   exact declaration text. Combine the two with a fresh `desk_snapshot`
   from [desk inspection](../anomalous.desk/readme.md) into a `live_wire`.
   The selected edge must be connected. Keep it private and quiet until
   `open_bond(producer, consumer, rule, live, now, expires, attended)`
   returns `decision.verdict.allowed`.
   On refusal remove or park the tentative edge. Enforce one active bond
   per input in the host's routing table.
4. Resolve fresh live state for **each** call. Use
   `emit_value(bond, live, value, now, attended)` with the actual output
   of the bound producer. A send requires attendance. A full slot refuses
   another send. The bond supplies the origin and classification.
5. Call `use_value(bond, live, purpose, now, attended)` for the approved
   receiver. Check `decision.verdict.allowed` before using the value.
   The host must dispatch immediately under the same serialized policy
   check. A wrong purpose or absent required attendance leaves the value
   available for a valid retry. Only arrangement and preference may be
   used unattended. A successful use empties the slot. A refusal returns
   no payload, origin, content type or label.
6. Call `revoke_bond(bond)` on withdrawal, replacement, disconnect or
   policy change, **even when the same edge may return before the next
   sample**. This discards the pending value and closes all aliases.
   Revoking either parent session prevents further operations. A bond
   observes that withdrawal and clears its slot on its next call. Revoke
   the bond explicitly to clear it immediately.

Supply monotonic ticks in one unit. The interval includes the opening tick
and excludes expiry. Rollback, elapsed lifetime, changed subject, package
text, placement, desk generation, page revision or link revision, a missing
or ambiguous input, and a parked wire retire the bond. Obtain fresh
approval to resume. An obsolete host snapshot cannot reveal changes that
the host omits. Always re-resolve it inside the operation.

## Wire values

| Content type | Valid fields |
| --- | --- |
| `text/plain` | `content` up to 65,536 bytes and `permille` equal to zero |
| `application/vnd.anomalous.usage-permille.v1` | Empty `content` and integer `permille` from 0 through 1000 |

Record the decision's `link` and `verdict.because` in the host ledger.
The [warrant names](../anomalous.warrant/readme.md) distinguish exposure,
emission, connection, purpose and attendance. Treat a decision as the
outcome of one operation. Never forward it as a credential.

This version supports direct card outputs only. It rejects producers
that require upstream ports and supplies no forwarding, conversion,
transport, durable audit or kernel rights. It never authorizes a verb.
See [ADR 0007](../../docs/adr/0007-hosted-wiring.md) and the
[headless Oculus check](../../docs/integrations.md#headless-oculus-wiring).
