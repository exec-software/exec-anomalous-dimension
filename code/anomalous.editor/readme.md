<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.editor

Use this hosted Linux module for multiline text files in Ny and Matrix.
The host chooses a trusted, stable absolute directory and one filename
after the user selects a file. Keep the directory and its ancestors under
host control for the whole save. These records do not grant access to
files. A package must never supply its own admission or saved baseline.

The [native document protocol](../anomalous.document/readme.md) keeps its
31-byte printable ASCII limit and reply matching rules.

## Open, edit and save

1. Call `open_editor_document(directory, name)` for an existing file or
   `new_editor_document(directory, name)` for a draft. Both return
   `Result<editor_document, text>`. A failed open never starts a new file.
   Even an empty draft needs a first save. A draft cannot overwrite a
   file, including one that appeared after the draft was created.
2. Show `document.content`. On a change call `edit_document(document,
   content)` and retain the returned document on success. Keep the original
   input in the editor if validation fails. `editor_dirty(document)`
   compares exact bytes to `document.baseline` and also checks whether
   the document has ever been saved or its last save is uncertain.
3. Use `editor_disk_state(document)` for an advisory check. It reports
   `current`, `changed`, `unavailable`, `new` or `outcome_unknown`. A
   draft can report `new` without proving the name is free. A missing,
   unreadable or oversized existing file is unavailable. No polling check
   authorizes a later write.
4. Call `save_editor_document(document)` and inspect the returned
   `editor_save.status`. Retain its `document` on every outcome.
   A successful save gives a new baseline. The input record is preserved.
   If the user typed while a worker was saving, apply those newer edits
   to the returned baseline with `edit_document`. Serialize saves for
   one open editor and discard stale worker deliveries.

| Status | What the editor should do |
| --- | --- |
| `saved` | Show the submitted revision as saved after publication and readback. |
| `unchanged` | The existing baseline still matches. No write occurred. |
| `changed` | Keep both versions. Offer a comparison, merge or a new name. |
| `busy` | A cooperating writer holds the destination lock. Retain the edits. |
| `unavailable`, `write_failed` | Check the file and directory. Do not fall back to creation or unconditional overwrite. |
| `outcome_unknown` | Publication may already be visible. Keep the dirty buffer. Explicitly reopen, compare and reconcile before saving again. Even undo cannot clear this state. |
| `invalid_text`, `too_large`, `invalid_baseline`, `digest_failed` | Keep the user's input and resolve the validation or runtime error. |

See the [Matrix consumer](../examples/editor.matrix) and [Ny tests](tests/editor.ny).
Matrix reads the same Ny module with `read everything from anomalous.editor`.
Hyphenated names such as `save-editor-document` select the same functions.

## Bounds and platform requirements

- Files contain zero through 1,048,576 bytes of well-formed UTF-8 without
  NUL. Empty content, a BOM, combining marks, tabs, CRLF, LF and a missing
  final newline round-trip byte for byte. A widget that normalizes line
  endings must preserve the user's preferred format separately.
- A leaf is at most 255 bytes. Empty names, dot components, path separators,
  colons, ASCII control characters, DEL and invalid UTF-8 are refused.
  Open the selected parent as the directory. There is no nested path input.
- The SDK reads a bounded, singly linked regular file through a verified
  directory identity. Replacement checks the saved SHA-256 while holding
  a cooperative lock and publishes from the same directory. Identical
  bytes at a different inode do not count as a content change. A writer
  ignoring the lock can race the last check. Extended attributes outside
  the SDK's permission and ACL contract may be lost on replacement.
- Creation uses durable, exclusive publication to the selected leaf.
  This route checks the admitted parent before and after the write.
  A parent renamed during creation is outside the trust contract. There
  is no guarantee against privileged mount changes or inode reuse.
- Use the Linux NIL SDK with verified rooted I/O, durable publication,
  SHA-256 and byte conversion. For a strict VM and native check use a
  matched LLVM development SDK such as `49977115` with
  `NIL_SDK=/absolute/sdk DIMENSION_EDITOR_NATIVE=1 make editor`.
  The older `7666887` and `75d2384` SDKs have interpreter-only verified
  replacement. Rebuild each consumer from source on its selected SDK.
