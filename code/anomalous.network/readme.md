<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.network

A hosted Ny or Matrix program can read a device report, an IPv4 lease or
an ordered firewall policy supplied by a trusted host. A local person and
an assistant can request different readings under separate permissions.

The input is **one observation from one boot**. Show the source and time
with it. Show unavailable when there is no verified report. A captured
lease does not establish current connectivity. Do not fill gaps with
example data or report the opening policy as the current policy.

## Try it

Set `NIL_SDK` to the directory containing `nilcompiler` and `nilinterpreter`.
From the kit root, run the following commands.

```sh
./dimension show anomalous.network
./dimension reactor code/examples/network.nildata firewall
./dimension stage build/network-includes anomalous.network
make network
```

Staging includes admission, application and warrant. The
[declaration](../examples/network.nildata) is a discoverable example
for a host implementation. Installing it alone provides no readings.

## Decide what may be shared

| Reading | Required host permission | Result of decoding |
| --- | --- | --- |
| `device` | `network.device.read` | Opened and retained flags, receive buffer count and refusal |
| `address` | `network.address.read` | Discovery and claim status, optional held IPv4 address and lease in seconds, refusal |
| `firewall` | `network.firewall.read` | Observation moment, optional shell sequence, default and ordered rules |

1. Authenticate the session and resolve the actual person or agent,
   placement, target and version of the captured observation. Use a new
   `target_generation` for every replacement, new boot or change in
   selected report. The kernel's shell sequence is local to one boot.
2. In the trusted host, call
   `network_read_issue(source, subject, reading, approved, now, expires)`
   with the exact declaration and the independent host decision for this
   disclosure. Keep the returned grant private. An untrusted caller
   cannot supply the decision or the clock.
3. With the target and session still serialized, recheck the host's
   permissions and the current subject. Revoke the grant on withdrawal.
   Call `network_read_consume(grant, source, subject, reading, now, attended)`.
   The first attempt spends the grant, including a refused attempt.
   Only release the selected local reading on an allowed verdict.
   Exporting data or contacting another host needs separate authorization.

The decoders below operate on data already in the caller's possession.
Keep the raw records on the trusted side and pass on only the permitted
fields. In particular the device and address views omit the MAC and
lease server. Admission cannot protect data already handed to a package.

## Decode one report

```ny
import anomalous.network

# The host isolated one complete show response and approved its use.
let reading = firewall_policy_read("asked", lines)
if reading.is_error() then return Result.Error(reading.unwrap_error()) end if
let policy = reading.unwrap()
for rule in policy.rules
    if rule.to_port.is_some() then println(Convert.i64_to_text(rule.to_port.unwrap())) end if
end for
```

- `network_device_read(line)` accepts one `kernel.network_device` record.
  A device may have opened without being retained. A reported refusal
  such as `absent` is a valid observation. A missing record is not.
- `network_address_read(line)` reads the initial
  `kernel.network_device.address` exchange. An offer alone never populates
  `address`. `lease_seconds` distinguishes an unspecified lease from zero.
- `firewall_policy_read("opening", lines)` expects the
  `kernel.network_device.policy` header followed by the declared number
  of `bootstrap_shell.firewall.rule` records tagged `opening`.
- `firewall_policy_read("asked", lines)` expects rules tagged `asked`
  followed by a `bootstrap_shell.firewall` summary with `did` equal to
  `show`. The sequence is an optional decimal string to preserve all
  64 unsigned bits. This record can come from a test or an operator.
  It carries no proof of identity, attendance or freshness.

Supply complete schema 1 records, each at most 1,024 bytes, without line
terminators. Reject embedded NUL before converting bytes to text. Never
assemble one response from separate logs or requests. Individual rules
have no request identifier. The reader rejects a missing or inconsistent
summary, missing selectors, unknown fields, mixed moments, gaps, duplicate
indices and more than eight rules. Keep the returned order. First match
wins. An absent option represents an explicit JSON `null`, meaning any.
Zero is an exact value. A source address and prefix appear together.

The host must label even a complete report as an observation. The current
shell can report zero rules and a refusing default if the policy is busy.
Its report alone cannot distinguish that case from an empty policy.
A rule permitting a protocol does not provide a handler for it. This
module cannot send a packet, ask the kernel for a report or change rules.

## Verify

The [Ny](tests/network.ny) and [Matrix](tests/network.matrix) tests
use selected records captured from ordinary headless boots of
[Anomalous e3b0e64](https://github.com/exec-software/exec-anomalous/commit/e3b0e64b6f4c682c688a007e9667862237d03198).
The default test runs offline. To repeat the capture, supply a trusted
ordinary x86-64 image built with `cargo xtask image` at that revision
and a Linux LLVM SDK for the optional native comparison.

```sh
DIMENSION_NETWORK_NATIVE=1 \
DIMENSION_NETWORK_IMAGE=/absolute/path/to/anomalous.img make network
```

The fixture uses two disposable QEMU overlays. One has a restricted
user-mode network with no forwarding and receives only `firewall show`
at the bootstrap prompt. The second has no NIC. The test does not touch
the running desktop or host firewall. See [ADR 0050](../../docs/adr/0050-network-observations.md).
