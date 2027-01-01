<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0093 · Preserve editor snapshots across hosted file operations

Proposed for the Linux hosted preview on 2027-01-01.

## Context

Bibliotaph needs multiline UTF-8 documents and a reliable answer to two
separate questions. Has the user edited a buffer since saving it? Has
someone else changed the file? An empty saved file and an empty unsaved
draft require different publication rules. The native adapter has a
separate task-bound protocol for at most 31 printable ASCII bytes.

## Decision

Provide one [Ny implementation](../../code/anomalous.editor/open.ny)
imported by both Ny and Matrix. Keep the native document protocol intact.
A trusted host admits a stable absolute directory and a single filename.
The directory identity, saved bytes, their digest and the current buffer
travel together. Construct independent records on edit and save because
assigning a record may alias its fields. Never advance the baseline after
a conflict, an uncertain publication, or a missing readback.

Limit content to one MiB of strict NUL-free UTF-8. Validate bytes before
text conversion, with no trimming, Unicode normalization or newline
conversion. Preserve all distinct draft and error states described in
the [public contract](../../code/anomalous.editor/readme.md).

Use NIL verified rooted reads for open and observation. On save, compare
the in-memory baseline digest and use verified conditional replacement
with the saved digest. It checks ownership, a singly linked regular file,
a cooperative lock, directory identity and content before renaming the
synced staged file. A draft uses durable exclusive creation. Check the
root first and verify the published digest through the original admission.
A failure after publication keeps the submitted edits, marks the result
uncertain and prevents a blind retry. Reconcile by opening a separate
snapshot and explicitly applying the desired edits.

## Tradeoffs

This API retains a full baseline and rereads bytes when checking the
disk. It detects a same-size change even with a matching timestamp.
Replacements with identical content and writes that ignore advisory locks
remain outside the conflict guarantee. Creation depends on a stable
host-controlled parent because durable no-clobber publication accepts a
path. The records are local host state, not unforgeable handles. User
consent, process isolation, UI input and file associations remain host
responsibilities. The strict VM can use older verified I/O than LLVM native.

## Verification

Use a matched Linux LLVM SDK at `49977115`. Run
`NIL_SDK=/absolute/sdk DIMENSION_EDITOR_NATIVE=1 make editor` and
`NIL_SDK=/absolute/sdk make document`. Verify that the
[Matrix example](../../code/examples/editor.matrix) publishes the exact
expected bytes in a fresh directory. The [Ny consumer](../../code/anomalous.editor/tests/editor.ny)
checks empty files, mixed newlines, combining marks, malformed scalar
encodings, invalid names, links, oversized input, racing creation,
conflicts, detached edits, changed roots and the uncertain-save latch.
Run the extracted package checks to exercise public module discovery.
