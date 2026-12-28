<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0028 · Parse integer text in a freestanding application

Accepted on 2026-12-28. Extends the [vessel library](0026-vessel-standard-library.md)
and uses the [post-boot loader](0027-post-boot-console.md) to test task state.

## Problem

An application can format numbers for the console, but it also needs to
read values and detect malformed or out-of-range fields. Hosted conversion
functions depend on libc, thread-local error state and locale services.
The vessel supports a single thread and has no TLS or dynamic loader.

## Decision

Share one C23 parser between `strtol`, `strtoul`, `strtoll`, `strtoull`,
`atoi`, `atol` and `atoll`. Expose the same symbols in the kit's
`<cstdlib>`. Use the C locale, the target's 64-bit long and long long,
and checked arithmetic from `<stdckdint.h>`. The parser accumulates an
unsigned magnitude so the magnitude of the signed minimum is representable.
It consumes valid digits after saturation, leaving the end pointer at the
first unconsumed byte. An incomplete prefix still converts its leading zero.

Provide a writable `errno` through an accessor backed by four zero-initialized
bytes in the application's state mapping. The C and C++ headers share this
cell. Each launch starts with a new zeroed mapping. Keep the parser and
accessor in the library's section-selecting link so existing applications
need no extra imports or state.

## Tradeoffs

The four `strto*` conversions accept bases 2 through 36 and base zero.
Use `0b` or `0B` for C23 binary input with base zero or two. A range error
sets `ERANGE` and saturates the result. An unsupported base sets `EINVAL`.
Successful conversion leaves the existing error value unchanged. Check the
end pointer for a missing number. Use the decimal `ato*` conveniences only
with representable input. The kit supplies no locale switching, floating
point conversions or thread-local errors. A future multithreaded runtime
will need a per-thread accessor.

## Verification

Run `make cc` for C and C++ boundary cases. On Linux with C23 binary parsing
in libc, `make cc-integer` compares the actual freestanding object under
prefixed symbol names to the host. Check values, end pointers and errors
for 40 edge inputs in 36 base modes plus 500,000 deterministic generated
cases. The edge inputs end immediately before a protected page.

Run `make cc-loader` against the assembled OS. The [readings example](../../code/examples/readings.c)
parses a mixed-base record and deliberately leaves a range error on exit.
The next launch must start at zero and produce the same output.
