<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.document

An editor can keep accepting edits while a save is in flight. When the
document service answers, only the submitted snapshot can become the saved
baseline. Replacing the current buffer with the reply would discard newer
edits. Marking that buffer clean would leave those edits unsaved.

[The Ny module](open.ny) provides two local checks, usable from Ny and Matrix.

- `valid_text(content)` accepts zero to 31 printable ASCII bytes, from space
  through `~`. It rejects control characters, non-ASCII text and oversized
  values without trimming or truncating them.
- `matches_save(pending, echoed, version)` compares two `save_snapshot`
  records. The document ID, handle generation, request ID, base version,
  editor revision and exact text must agree. The new store version must
  advance by one. All five numeric fields and the new version must fit
  positive `i64`. Reject larger protocol values before converting them.

## Using the result

1. Retain the submitted snapshot independently of the current buffer.
2. On an authenticated, successfully decoded **saved** response, compare
   its echoed fields and new version against that pending snapshot.
3. On a match, record the submitted bytes as the baseline, update the store
   version and retire the request. Compare the current bytes with this
   baseline to decide whether to show unsaved changes.
4. On a mismatch, leave the baseline untouched. If a reply went missing,
   keep the outcome unknown and the editor dirty, even after undo. The
   service may already have accepted the save.

The caller tracks the active request and consumes it once. Repeating the
same comparison yields the same answer. These helpers provide no transport,
authentication, replay protection or storage. A delivery receipt alone says
nothing about a save, and an accepted RAM snapshot can still be lost.

## Example and evidence

The [Matrix example](../examples/document.matrix) models a late reply with
local data. From the kit root, run `NIL_SDK=/path/to/sdk code/tests/backend.sh`
to compile and execute that example and the [Ny checks](../tests/backend/document.ny).
The example prints `Saved revision 2. Newer edits remain unsaved.`

The contract follows Anomalous ADR 0056, *Prove task-bound native document
open and save*, the document protocol's text validation and the opened
editor's `acknowledge_save` checks. The kit tests exercise these local rules
under the NIL interpreter. They do not start the native service.
