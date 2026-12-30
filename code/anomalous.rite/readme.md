<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.rite

A rite is a named kernel operation. A vessel (supervised service) uses
the host binding provided at admission. The kit keeps kernel numbers,
right bits and payload layouts out of application code.

The [Ny module](open.ny) exports seven functions. Matrix imports the same
module. The standalone NIL interpreter refuses host calls. Running them
requires a native host, the correct rights and a valid call sequence.

## Public operations

| Function | Contract |
| --- | --- |
| `console_write(message)` | Send 1–4,056 bytes of NUL-free UTF-8. Check the committed byte count. Invalid length can trap in the native host. |
| `session_input_read()` | Wait for inserted text on the authorized session route. Use or copy it before the next read reuses the storage. |
| `task_yield()` | Yield the processor and return the cumulative yield count on resumption. |
| `display_fill(x, y, width, height, colour)` | Fill up to 1,338 pixels with one `0x00RRGGBB` colour. Use nonnegative coordinates and positive extents. Returns the submitted RGB byte count or −1 for an invalid patch. |
| `port_declare(endpoint_slot, tags)` | Request an export within the exposure the host assigned. Returns the port slot, including zero, or −1 on refusal. Refusal clears the cached reference. |
| `endpoint_send(bond_slot, message)` | Send 1–32 printable ASCII bytes through the current port. Returns 1 if accepted, 0 on refusal, missing port or invalid text. The label comes from the declared port. |
| `endpoint_receive(endpoint_slot, purpose)` | Return borrowed text or an empty string on refusal. A refused purpose leaves the message queued. Copy the result before the next receive. Purposes outside the unsigned 32-bit range trap in this native binding. |

The [QEMU check](../../docs/adr/0003-vessel-links.md) exercises
these calls inside the OS fixture. Its admitted vessel has a defined message
sequence, surface, and lifetime. Linking another program does not admit it.

For guest pages, see the [proposed panel and activation contract](../../docs/roadmap.md#guest-page-surface).
A filled patch has no input identity. Inserted text provides no evidence
of a click or of which control has keyboard focus.

## C11 and C++20

[The example](../examples/hello.c) binds a local console. For a complete
vessel build, [vessel.h](vessel.h) supplies `anomalous_rite_vessel_host()`.
That adapter requires seven native symbols at link time. Both languages
use the same C linkage. [Compile and link a vessel](../../readme.md#build-c-and-c-for-anomalous)
with the NIL SDK. The [mixed guest check](../../docs/adr/0025-clang-vessel-builds.md)
executes a C and C++ helper inside the Ny fixture. The rite calls in that
check still originate in Ny.

1. Zero-initialize an `anomalous_rite_scope` once. Keep its address stable
   until every handle, including stale copies, has gone out of use.
2. Pass that scope, the callback table and a handle destination to
   `anomalous_rite_open`. Check for `ANOMALOUS_OK` before using the handle.
3. Enumerate with `anomalous_rite_at` until the name is null, or look up a
   name with `anomalous_rite_reflect`. A missing callback is `ANOMALOUS_UNAVAILABLE`.
4. Each `anomalous_call_*` returns a status and a value. Read the value only
   on success. Console extents include the final NUL. Reserve at least
   `ANOMALOUS_INPUT_CAPACITY` bytes for a session read so the adapter can
   copy the entire reply before the next call. For link sends, include the
   final NUL in the extent. For receives, supply at least
   `ANOMALOUS_LINK_CAPACITY` bytes (33). A refused port, send or receive
   returns `ANOMALOUS_REFUSED`. Port slot zero is a valid success.
5. Serialize access and call `anomalous_rite_close`. It invalidates all
   copies of the handle, clears the table and calls the optional release
   function once. A later open on that scope has a different generation.

The C checks exercise local callbacks and native symbol resolution.
A callback that traps cannot return an error status.

## Authority and limits

The fixture grants only the operations required for the current run.
It provisions two task-owned endpoints, one bond, one port allowance
and one purpose. The port reference is valid only within that launch.
The host assigns the agent's attendance. A program cannot grant itself
permission by setting a flag or presenting a package declaration.

A supervisor can also withdraw a held right between calls on an idle
channel. In the sixth Ny run, an attended agent opens its port, loses
`endpoint_send` and gets a refusal with zero bytes queued. Its exit right
still works. There is no guest operation that changes a grant.

The demonstration uses local loopback. It provides no external network
access, persistent identity, or general application admission. The
[manifest](dimension.nildata) keeps physical input, explicit exit,
arbitrary display updates and both semantic surface operations specified.
Task exit belongs to the host binding.
