<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0003 · Expose bonded messaging to the supervised Ny vessel

Accepted for the fixed x86-64 vessel on 2026-12-25. This extends the reach
recorded in [0001](0001-verify-dimension-reach.md). The production criteria
in [0002](0002-application-packages.md) remain open.

## Decision

Expose `port_declare`, `endpoint_send` and `endpoint_receive` through
[anomalous.rite](../../code/anomalous.rite/readme.md). The native binding
retains one current port reference. A failed declaration clears it. Send
takes the bond slot and printable text. The kernel supplies the label from
the port. Receive requires an endpoint slot and purpose. A refusal returns
an empty string, so the binding accepts only nonempty messages. Text is
limited to 32 printable ASCII bytes. The kernel preserves the exact length.

The supervisor controls the actor, the admitted exposure, both endpoints,
the bond and the purpose rule. The program can observe a refusal and decide
what to do next. No public call grants authority or asserts attendance.

## Qualification

Set `ANOMALOUS_ROOT` to an Anomalous checkout with its pinned runtime and
run the following command from the kit.

```sh
ANOMALOUS_REVISION=5935c5850ace0133a6f5bb571075aa3d214b6734 make vessel
```

[The runner](../../code/tests/vessel.sh) stages that OS revision, replaces
direct host calls with the public Ny wrappers and checks for all seven calls
in the compiled NIL. The source inspector follows the wrappers for the
ordered yield and console checks. The native import checks, host assembly,
kernel and transcript verifier come from the OS revision.

In addition to console, input, yield, failure and drawing, the QEMU oracle
requires two launches of the same linking code with identical rights.

| Supervisor policy | What the executing guest must observe |
| --- | --- |
| Attended agent | An unlabelled port fails. The allowed port sends `hello`. Purpose 99 fails without consuming the message. Purpose 7 receives the five bytes. Ny exits 43. |
| Unattended agent | The same port checks run. The kernel denies the send before copying its body. The queue stays empty. Ny exits 22. |

The OS checks task and mapping cleanup, endpoint and sigil withdrawal,
the decision ledger and frame accounting. The C11 adapter is tested with
callbacks and a relocatable link against the native assembly. No C guest
is booted. Matrix imports the Ny interface and participates in the guest's
session reply. The link sequence itself runs in Ny.

## Limits

This loopback models an outward consequence without network access. A
test supervisor supplies attendance, fixed identities and fresh private
tables. The normal OS image excludes the fixture. Neither a Reactor
declaration nor a settings record authorizes a guest transaction. General
package admission, authenticated decisions and a kernel-mediated settings service remain
separate work.
