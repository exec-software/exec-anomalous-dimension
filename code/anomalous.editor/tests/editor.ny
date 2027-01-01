# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.editor_checks

import anomalous.editor
import nil.std.core
import nil.std.io
import nil.std.text
import nil.std.system.std_sys

fn rejected_bytes(root: text, data: array<u8>) -> bool
    if not write_bytes_durable(root + "/bad.bin", data, true).unwrap_or(false) then return false end if
    let loaded = open_editor_document(root, "bad.bin")
    return loaded.is_error() and loaded.unwrap_error() == "invalid_text"
end fn

fn check_encoding(root: text) -> bool
    let nul: array<u8> = [65 as u8, 0 as u8, 66 as u8]
    let overlong: array<u8> = [192 as u8, 128 as u8]
    let stray: array<u8> = [128 as u8]
    let short_pair: array<u8> = [195 as u8]
    let wrong_tail: array<u8> = [225 as u8, 128 as u8, 65 as u8]
    let overlong_three: array<u8> = [224 as u8, 159 as u8, 191 as u8]
    let surrogate: array<u8> = [237 as u8, 160 as u8, 128 as u8]
    let overlong_four: array<u8> = [240 as u8, 143 as u8, 191 as u8, 191 as u8]
    let past_max: array<u8> = [244 as u8, 144 as u8, 128 as u8, 128 as u8]
    let truncated: array<u8> = [240 as u8, 159 as u8, 152 as u8]
    return rejected_bytes(root, nul) and rejected_bytes(root, overlong) and
           rejected_bytes(root, stray) and rejected_bytes(root, short_pair) and
           rejected_bytes(root, wrong_tail) and rejected_bytes(root, overlong_three) and
           rejected_bytes(root, surrogate) and rejected_bytes(root, overlong_four) and
           rejected_bytes(root, past_max) and rejected_bytes(root, truncated)
end fn

fn main() -> i32
    let root = nil::std::system::arg(0)
    if open_editor_document(root, "missing.md").is_ok() or exists(root + "/missing.md") then return 1 end if
    if new_editor_document(".", "x").is_ok() then return 2 end if
    let denied: array<text> = ["", ".", "..", "/absolute", "a/b", "a\\b", "x:y", "a\nb"]
    for name in denied
        if new_editor_document(root, name).is_ok() then return 3 end if
        if open_editor_document(root, name).is_ok() then return 4 end if
    end for
    let rejected: array<text> = ["symlink.txt", "hardlink.txt", "oversized.txt"]
    for name in rejected
        if open_editor_document(root, name).is_ok() then return 5 end if
        let collision = new_editor_document(root, name).unwrap()
        let denied_save = save_editor_document(edit_document(collision, "mine").unwrap())
        if denied_save.status == "saved" or denied_save.document.content != "mine" then return 6 end if
        if not editor_dirty(denied_save.document) then return 7 end if
    end for
    if not check_encoding(root) then return 8 end if

    let draft = new_editor_document(root, "café.md").unwrap()
    if not editor_dirty(draft) or editor_disk_state(draft) != "new" then return 9 end if
    let empty = save_editor_document(draft)
    if empty.status != "saved" or editor_dirty(empty.document) then return 10 end if
    if not editor_dirty(draft) or draft.has_baseline then return 11 end if
    let opened = open_editor_document(root, "café.md").unwrap()
    if opened.content != "" or opened.baseline != "" or not opened.has_baseline then return 12 end if
    if save_editor_document(opened).status != "unchanged" then return 13 end if

    let body = "line one\r\nline two\n\tcafé 世界 😀 é\n012345678901234567890123456789012345"
    let pending = edit_document(opened, body).unwrap()
    let newer = edit_document(pending, "next").unwrap()
    if opened.content != "" or pending.content != body or not editor_dirty(pending) then return 14 end if
    if editor_dirty(edit_document(pending, "").unwrap()) then return 15 end if
    let committed = save_editor_document(pending)
    if committed.status != "saved" or editor_dirty(committed.document) then return 16 end if
    if newer.content != "next" or not editor_dirty(newer) or not editor_dirty(pending) then return 17 end if
    if editor_disk_state(opened) != "changed" or editor_disk_state(committed.document) != "current" then return 18 end if
    let observed = open_editor_document(root, "café.md").unwrap()
    if observed.content != body or observed.baseline != body or observed.digest == opened.digest then return 19 end if

    let competing = save_editor_document(edit_document(draft, "racing creator").unwrap())
    if competing.status != "changed" or competing.document.content != "racing creator" then return 20 end if
    let stale = save_editor_document(newer)
    if stale.status != "changed" or stale.document.content != "next" or stale.document.baseline != "" then return 21 end if
    if not editor_dirty(stale.document) or open_editor_document(root, "café.md").unwrap().content != body then return 22 end if
    if save_editor_document(opened).status != "changed" then return 23 end if

    let mut uncertain = edit_document(observed, "undo").unwrap()
    uncertain.uncertain = true
    let undone = edit_document(uncertain, body).unwrap()
    if not editor_dirty(undone) or editor_disk_state(undone) != "outcome_unknown" then return 24 end if
    if save_editor_document(undone).status != "outcome_unknown" then return 25 end if
    let mut stale_root = edit_document(observed, "mine").unwrap()
    stale_root.identity = "retired"
    let unavailable = save_editor_document(stale_root)
    if unavailable.status != "unavailable" or unavailable.document.content != "mine" then return 26 end if
    let mut corrupt = edit_document(observed, "mine").unwrap()
    corrupt.baseline = "never saved"
    if save_editor_document(corrupt).status != "invalid_baseline" then return 27 end if
    if open_editor_document(root, "café.md").unwrap().content != body then return 28 end if
    let cleared = save_editor_document(edit_document(observed, "").unwrap())
    if cleared.status != "saved" or editor_dirty(cleared.document) then return 29 end if
    if open_editor_document(root, "café.md").unwrap().content != "" then return 30 end if
    # Deletion cannot turn a conditional replacement into creation.
    let retry = edit_document(cleared.document, "retained after deletion").unwrap()
    let leaf = root + "/café.md"
    let lock = acquire_file_lock(leaf, false)
    if lock.is_error() then return 31 end if
    let busy = save_editor_document(retry)
    if not release_file_lock(lock.unwrap()).unwrap_or(false) then return 32 end if
    if busy.status != "busy" or busy.document.content != retry.content then return 33 end if
    if open_editor_document(root, "café.md").unwrap().content != "" then return 34 end if
    if not nil::std::io::delete(leaf).unwrap_or(false) then return 35 end if
    let vanished = save_editor_document(retry)
    if editor_disk_state(retry) != "unavailable" or exists(leaf) then return 36 end if
    if vanished.status == "saved" or vanished.document.content != retry.content then return 37 end if
    println("editor checks passed")
    return 0
end fn
