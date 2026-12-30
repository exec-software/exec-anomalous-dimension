<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0062 · Convert Unix timestamps and provide a frozen UTC reading

Accepted on 2026-12-30. Extends [launch inputs](0060-console-startup.md).

## Problem

A port needs to decode file timestamps and produce the same dates on
Linux and in a vessel. The console profile enters Ny before the kernel
arms timer interrupts and keeps them masked. The separate
[native program clock](https://github.com/exec-software/exec-anomalous/blob/d984b2a7898237002e0601a9af002da2485d35ea/docs/adr/0158-qualify-task-bound-native-monotonic-clock.md)
requires its own grant and entry gate. The console has neither that
grant nor a CPU accounting service.

## Decision

Use signed 64-bit Unix seconds and the proleptic Gregorian calendar, with
86,400 seconds per day. Both local and UTC civil time use UTC year-round.
Convert dates with integer arithmetic in 400-year eras. Interpret negative
timestamps relative to the preceding midnight. Normalize out-of-range
fields in `timegm` and `mktime`. If the normalized year cannot fit in
`tm_year`, report `EOVERFLOW` and leave the destination unchanged.

Provide the nine portable `tm` fields and C-locale formatting in
`<time.h>`. The two C++ profiles share `<ctime>`. The functions ending in
`_r` use caller storage. The others share one task-local calendar and one
26-byte text buffer. The linker selects only the functions in use.

Follow the [provisioned sample precedent](https://github.com/exec-software/exec-anomalous/blob/d984b2a7898237002e0601a9af002da2485d35ea/docs/adr/0219-qualify-durable-native-antimatter-setup.md)
for reproducible runs. A launch may supply `ANOMALOUS_UTC` through its
existing explicit environment. Parse a signed decimal count of seconds,
with one to nine digits after an optional decimal point. Normalize negative
fractions to nonnegative nanoseconds. Return that fixed instant from
`time`, `timespec_get(TIME_UTC)` and `clock_gettime(CLOCK_REALTIME)`.
The kernel, executable format, startup protocol and task rights stay
unchanged. The host environment is never inherited.

## Tradeoffs

A caller can choose any sample. It cannot establish trusted time or
measure elapsed work. An absent sample sets `ENOSYS`. Malformed or
unrepresentable samples set `EINVAL` or `EOVERFLOW`. A legitimate Unix
second of -1 can be distinguished with `timespec_get`. A failed `time`
also writes -1 to a non-null output as specified by C.

Monotonic time, CPU time and clock resolution stay unavailable. The
corresponding reads report failure and `ENOSYS`. A live provider needs
a separately authorized service. Local time zones, daylight saving,
leap-second tables and floating-point `difftime` remain outside this profile.

## Verification

Run `make cc-calendar` to compare all 146,097 days in a Gregorian cycle
with Linux in UTC, including ISO week dates. Check normalization, signed
year limits, overflow and output bounds. Run `make cc-time` with a large
binding and an assembled OS checkout to compare sixteen launches. Include
a timestamp captured on the host, absent and malformed values, dates on
both sides of 1970 and the first second beyond signed 32-bit time. Set
`ANOMALOUS_TEST_GXX=1` to compare GNU and default C++ outputs. An installed
binding supports `./code/tests/cc-time.sh --link-only` without a boot.
