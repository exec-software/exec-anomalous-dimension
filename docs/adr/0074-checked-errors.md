<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0074 · Catch checked container errors across C++ header profiles

Accepted on 2026-12-31. Extends [DWARF exceptions](0073-cxx-exceptions.md)
and [freestanding GNU strings](0061-gnu-strings.md).

## Problem

An exception-capable compiler can still terminate the task on a failed
`vector::at`. GNU 13 and 14 deliberately provide terminating helpers in
their freestanding headers. A port processing multiple requests needs to
recover from one invalid index without discarding the remaining work.
An error object may outlive the input buffer and cross an archive boundary
where only the bundled headers are available.

## Decision

Supply one `<stdexcept>` implementation in exception-enabled builds. Define
the standard logic and runtime error hierarchies with the same representation
in the bundled and GNU profiles. The constructor takes a copy of the text.
A string argument supplies its C string, so the ABI implementation needs no
GNU string layout. Reference-count immutable storage in a single-threaded
task so copy construction and assignment are non-throwing and need no new
allocation. The final owner releases the message.

Select out-of-line checked operations in the GNU 13/14 freestanding overlay
when exceptions are enabled. Preserve the installed headers and the original
termination path in other builds. Provide the type descriptor used by GNU
string capacity reduction through its declared key function. This satisfies
a type reference in a catch clause and adds no thread cancellation service.

## Tradeoffs

Building a message may itself throw `std::bad_alloc`. GNU bounds diagnostics
are formatted in a 256-byte temporary with the existing C formatter. If the
format is unsupported or would be truncated, throw the same exception type
with a generic diagnostic. User-supplied exception messages have no such
buffer limit. The constructor accepts types with a compatible `c_str()`
member as well as GNU strings. The one-thread ownership model does not
support sharing exceptions between threads or with a host C++ library.

## Verification

Run `make cc-checked` with GNU 13 or 14, NIL with exception support and the
expanded floating-point console. Compare the inventory program with Linux.
The caller uses GNU containers and calls an archive built with the bundled
headers. Verify that out-of-range, length, domain and argument errors
survive a catch by base and rethrow. Continue processing valid records.
Exercise all three runtime-error subclasses and retained messages after
their source buffers have been overwritten or destroyed. Repeated 2 KiB
messages cumulatively exceed the target arena.

Run `make cc-vector cc-string cc-string-view` separately to confirm the
exception-disabled behavior. The extracted distribution runs the checked
inventory link and Linux comparison when the GNU checks are enabled.
