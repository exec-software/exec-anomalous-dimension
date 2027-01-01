<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0082 · Use the GNU double-ended queue on the expanded console

Accepted on 2027-01-01. Extends [GNU vectors](0041-gnu-vector.md)
and [checked access](0074-checked-errors.md).

## Problem

The NIL pattern engine stores parsed nodes in a deque. Appending a node
must preserve references to earlier ones. The public freestanding GNU
headers omit this container, and changing the engine's representation
would introduce a separate port to maintain.

## Decision

Select the installed GNU 13 or 14 deque implementation for the same
non-debug Anomalous profile as vector. Use Dimension's existing
allocator, placement construction and checked-access hooks. Forward
declare the input iterator named by GNU's internal overloads so the
compiler can parse their declarations. Provide C++20 erase helpers
using remove and range erasure. Leave hosted inclusion to the vendor.

## Tradeoffs

The GNU block map can grow independently of its elements. Block and map
storage compete for the same bounded heap as strings and vectors. This
relies on private GNU header interfaces. It neither adds stream input nor
qualifies another libstdc++ release. Checked access needs the exception
profile to recover from an invalid position.

## Verification

Run `make cc-deque` with each supported GNU header set. Check the header
dependencies and link both profiles without imports. Compare Linux and
Anomalous across 24 rounds per launch, including growth at both ends,
middle insertion, erase with a move-only predicate, copying, moving,
resizing and reuse. The checked run must also catch 24 range errors.
Use `code/tests/cc-deque.sh --link-only` without a guest.
