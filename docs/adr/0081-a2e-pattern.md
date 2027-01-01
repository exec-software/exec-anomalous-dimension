<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0081 · Qualify the A2E binary pattern adapter

Accepted on 2027-01-01. Extends [binary output](0078-writable-streams.md)
and [GNU deque support](0080-gnu-deque.md).

## Problem

A2E's Linux pattern adapter uses the NIL parser, compiler and matcher.
A port has to preserve binary requests and replies, typed exceptions,
exit status, syntax diagnostics and resource-limit behavior. The ordinary
matcher retains a per-thread program cache. The console has a single task,
no thread-local storage and a 256 KiB heap. For a nested repetition the
guest originally exhausted the heap while expanding code and returned
the generic error before reaching NIL's instruction limit.

## Decision

Build the pinned adapter unchanged. Use the NIL compiler's single-use
matcher build for the guest and the default cached build on Linux.
The shared compiler checks the cost of lowering before allocating the
expanded instruction array. The guest uses the expanded floating-point
profile, exceptions and separate input and binary stdout files.

Run A2E's original search check on Linux against its direct SDK bridge,
independent vectors and command-line adapter. Record the requests,
replies and return codes in order. Boot the approved guest for each
request, compare the full task status in the transcript as well as the
launcher status, and require the previous destination to survive failed
requests. Run the maximum successful reply and both expensive limit cases
again with two stack fill bytes.

## Tradeoffs

An independent boot per request tests the actual deployment protocol but
costs time. Capturing Linux exchanges keeps guest boot time outside the
upstream subprocess timeout. This qualifies the one-request adapter on
the upstream search corpus. It does not exercise the complete A2E runtime,
global NIL validation, arbitrary SDK-sized inputs or a persistent cache.
Valid patterns can still require more space than the guest heap allows.
Stack write depths are lower bounds for these inputs.

## Verification

Follow the [application instructions](../integrations.md#run-the-a2e-pattern-adapter).
Run `make cc-a2e-pattern` with each supported GNU header set. Expect 30
binary replies, two rejected oversized replies, seven malformed requests
and six extra instrumented launches. Use `code/tests/cc-a2e-pattern.sh --link-only`
to check pinned sources, the Linux suite and all three guest links.
