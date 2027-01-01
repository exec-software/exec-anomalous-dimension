<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.hardware

A trusted Ny or Matrix host can show a person or an assistant one approved
observation. This module decodes supplied reports. It has no live device
channel, BAR control, storage handle, interrupt route or timer service.

## Try it offline

Set `NIL_SDK` to an installed Linux SDK, then run these commands at the
kit root.

```sh
./dimension show anomalous.hardware
./dimension reactor code/examples/hardware.nildata Radeon
./dimension stage build/hardware-includes anomalous.hardware
make hardware
```

The [headless declaration](../examples/hardware.nildata) is discoverable
through Reactor. Its six verbs request separate rights. The host must
supply a verified capture, the identity and the decision for every request.
No driver, live service or standing permission is installed by the example.

## Select one observation

| Reading | Permission | Returned information |
| --- | --- | --- |
| `display` | `hardware.display.read` | Boot framebuffer width, height and bit depth, or a VGA text fallback |
| `aperture` | `hardware.aperture.read` | Radeon BAR0 byte length, total and visible VRAM, full visibility and independent programming evidence |
| `pcie` | `hardware.pcie.read` | One function's counts of resizable and independently measured BARs, MSI-X observation status and optional vector count, enable and mask state |
| `clock` | `hardware.clock.read` | Measured time-stamp counter frequency in hertz with PIT delivery unchanged |
| `ports` | `hardware.ports.read` | Counts of implemented, linked, empty and unresolved AHCI ports |
| `dma` | `hardware.dma.read` | Outcome of one isolated q35 controller diagnostic, with a byte count only for a verified sector |

Keep the raw records and grant inside the host. Bound input before
converting bytes to text. Reject embedded NUL, incomplete lines and
truncated reads there. A record is one flat, printable ASCII schema 1
JSON object of at most 1,024 bytes without its line terminator. Escape
sequences, unknown fields and duplicate keys are refused. Provide one
record per reading, with the PCIe exception below.

- `display` reads `boot.display.ready` or `boot.display.fallback`. A frame
  inherited from firmware does not identify an adapter or prove mode setting.
- `aperture` reads `vesper.radeon.aperture` from the trusted Radeon
  [collector](https://github.com/exec-software/exec-anomalous-vesper-radeon/blob/b64b5fdbd97b1b0fb8e8c287e9ddeadfe307bbbd/scripts/amd-display.sh).
  Treat a failed collection as unavailable. Never reuse a prior success.
  Bit `n` of the normalized mask means `2^(20+n)` bytes for `n` from 0 to 27.
  The assigned value must be supported. The optional control reading must
  agree. The collector uses `-1` when it cannot independently read the
  encoding. Even full visibility then leaves `programming_observed` false.
- `pcie` reads `platform.pcie.refused` or one `platform.pcie.configuration`
  followed by its zero to six `platform.pcie.rebar` records in BAR order.
  When `msix` is true, include exactly one final `platform.pcie.msix` or
  `platform.pcie.msix_refused`. The result distinguishes `absent`,
  `unmeasured` and `observed`. No vector count is inferred for an unmeasured
  display. The host must preserve contiguity and boot identity. A function
  selector can recur in a later boot. A generic resource report can never
  stand in for the Radeon collector.
- `clock` reads `platform.tsc.calibrated` or `platform.tsc.refused`.
  Success requires three samples against a 100 MHz HPET and a verified
  restoration of the reference timer.
  The PIT continues to deliver ticks. The measurement supplies neither
  time of day nor authority to install a timer.
- `ports` reads `platform.ahci.ports` or `platform.ahci.refused`.
  Unresolved ports are implemented ports with neither a confirmed link
  nor an empty status. A link alone cannot establish that a disk is ready.
- `dma` reads `platform.dma.recovered`, `platform.dma.read` or
  `platform.dma.refused`. The receive-engine check has no payload.
  The separate read check requires the expected disposable device,
  sector and byte count plus confirmed stop, address restoration, scrub,
  accounting and unmap.

## Keep approval and disclosure together

1. Resolve the live person or agent, placement, session, immutable sample
   and target generation under the host's serialized owner. Change the
   generation on a new boot, a replacement or a different reading. Verify
   the exact installed edition and the independent host policy.
2. Call `hardware_read_issue(source, subject, reading, approved, now, expires)`.
   Here `source` is the exact application declaration. Use monotonic ticks
   and a private [admission subject](../anomalous.admission/readme.md).
   Retain the grant only when `issued.verdict.allowed` is true.
3. Immediately before disclosure, resolve all live inputs again. Include
   the current policy and installation in `still_allowed`. Call
   `hardware_read_consume` once with the host-selected record array.

```ny
let result = hardware_read_consume(issued.grant, current_source, current_subject,
    "aperture", [selected_line], still_allowed, current_tick, attended)
if result.is_error() then return Result.Error(result.unwrap_error()) end if
let view = result.unwrap()
if view.aperture.is_some() then
    let capacity = view.aperture.unwrap()
    println(Convert.i64_to_text(capacity.visible_bytes))
end if
```

The first attempt spends every alias, even on denial or malformed input.
Revoke a pending grant with `revoke_admission` on session or policy change.
The [installed example](tests/installed.ny) compares the verified
inventory generation at use. A replacement with identical declaration
text still requires fresh approval. Keep the installation and report
generations separate.

Only release the detached result. Label it with its verified source and
capture time. `observed` describes a measurement. `qualified` covers only
`q35_receive_recovery` or `q35_disposable_read` on the isolated fixture.
`unavailable` records a known refusal or fallback. `outcome_unknown` means
the operation or retirement could not be confirmed. Do not infer success,
safe reuse or permission to retry. A missing, untrusted or malformed report
gives no usable observation.

## Verification

[Ny](tests/hardware.ny) and [Matrix](tests/hardware.matrix) exercise staged
consumers against [selected reports](tests/hardware.jsonl). Set
`DIMENSION_HARDWARE_NATIVE=1 make hardware` to compare strict VM and native
execution, including the byte-for-byte inventory after replacement.
[ADR 0085](../../docs/adr/0085-hardware-observations.md) records sources,
coverage and the limits of the evidence.
