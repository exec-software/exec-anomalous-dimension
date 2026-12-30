<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0059 · Supply arguments, environment and named files per launch

Accepted on 2026-12-30. Extends [launch input](0029-launch-input.md)
and the [expanded console](0056-expanded-console.md).

## Problem

A command-line port needs to distinguish an empty argument from a missing
one, look up configuration and open more than one file. Earlier applications
receive a fixed program name and one optional binary input. Interpreting a
prefix of that input as configuration would change existing applications
whenever an ordinary file happened to begin with the prefix.

## Decision

At the final C or C++ link, `--startup` selects the structured entry
adapter and defines the reserved global absolute symbol
`__dimension_startup_v1` with value 1. The approved ELF covers this
choice. The launcher reads the symbol table of the bytes it will send.
With no marker it preserves raw `--input` and rejects the new options.
With the marker it always frames file bytes, even for `--input` alone.
Use the updated launcher with these programs. An older launcher cannot
distinguish the two input conventions.

The launcher collects only explicit `--arg VALUE`, `--env NAME=VALUE`,
`--file NAME PATH` and `--input PATH` options up to the next executable.
It takes regular-file snapshots before boot. Nothing is inherited from
the host environment. The existing loader binds the complete snapshot
to one approved ELF and launch index, verifies its digest and releases
its staging memory. No OS permission, path lookup or new rite is needed.

### Snapshot representation

No options means no snapshot. Otherwise the snapshot has the following
fields in order. All integers are unsigned and little-endian. There is
no padding. Strings are uninterpreted bytes terminated by a zero byte.

| Field | Representation |
| --- | --- |
| Format | Four ASCII bytes `DMS1` |
| Counts | Three 16-bit counts for extra arguments, environment and files, then a 16-bit zero |
| Arguments | Up to 63 strings, including empty strings, in command-line order |
| Environment | Up to 32 strings of the form `NAME=value`. Names match `[A-Za-z_][A-Za-z0-9_]*` and are unique. Split at the first equals sign. |
| Files | Up to eight entries with a name of 1 to 255 bytes, its terminator, a 32-bit length and that many binary bytes. Names are unique. `--input` supplies the entry named `input`. |

The guest checks bounds before advancing a cursor and requires an exact
end. Invalid data returns status 126 before the application runs. The
normal entry gets a writable copy of its configured name, pointers into
the task's own writable argument bytes and a final null pointer.
`main(void)` can also use the environment and files. The pointer tables,
name and snapshot stay live through normal exit handlers. No application
heap space is consumed. `getenv` returns null for an unknown name.
`fopen` matches names byte for byte. The existing four independent file
handles and the separate standard input cursor are unchanged.

## Tradeoffs

Arguments, environment, names, lengths and file contents share one
65,536-byte limit, regardless of the executable layout. A lone structured
`--input` can carry 65,514 bytes. Raw applications retain all 65,536 bytes.
The adapter consumes additional code and static state. Programs can reveal
their inputs through console output, and command-line options may be visible
to host tools. Keep credentials out of these options.
There is no directory traversal, persistent storage or environment mutation
API.

## Verification

Run `make cc-startup` with the compiler SDK and an assembled OS checkout.
Check the Python encoder, hosted C parser, malformed frames, link selection,
Linux comparison, task isolation, full snapshot and legacy raw inputs.
Use `./code/tests/cc-startup.sh --link-only` with an installed binding to
exercise the offline build. Run `make cc-loader cc-input` for existing
applications and `make verify-package` for a fresh installation.
