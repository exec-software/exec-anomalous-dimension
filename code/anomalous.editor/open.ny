# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.editor

import nil.std.core
import nil.std.io
import nil.std.text

# The trusted host selects a stable directory and a single leaf.
# These snapshots are values, never proof of authority.
pub struct editor_document
    directory: text
    identity: text
    name: text
    content: text
    baseline: text
    digest: text
    has_baseline: bool
    uncertain: bool
end struct

pub struct editor_save
    status: text
    document: editor_document
end struct

# Validate before conversion, including overlongs, surrogates and U+10FFFF.
fn editor_bytes(data: array<u8>) -> bool
    let n = data.len()
    if n > 1048576 then return false end if
    let mut i: i32 = 0
    while i < n
        let lead = data[i] as i32
        if lead == 0 then return false end if
        i = i + 1
        if lead >= 128 then
            if lead < 194 or lead > 244 or i == n then return false end if
            let second = data[i] as i32
            if (lead == 224 and second < 160) or (lead == 237 and second > 159) or
               (lead == 240 and second < 144) or (lead == 244 and second > 143) then
                return false
            end if
            let mut remaining: i32 = 1
            if lead >= 224 then remaining = remaining + 1 end if
            if lead >= 240 then remaining = remaining + 1 end if
            if remaining > n - i then return false end if
            while remaining > 0
                let b = data[i] as i32
                if b < 128 or b > 191 then return false end if
                i = i + 1
                remaining = remaining - 1
            end while
        end if
    end while
    return true
end fn

fn editor_leaf(name: text) -> bool
    if name == "" or name == "." or name == ".." or name.len() > 255 then return false end if
    let data = to_bytes(name)
    if not editor_bytes(data) then return false end if
    for value in data
        let b = value as i32
        if b < 32 or b == 47 or b == 58 or b == 92 or b == 127 then return false end if
    end for
    return true
end fn

# A draft does no I/O on its leaf. The exclusive create occurs on save.
pub fn new_editor_document(directory: text, name: text) -> Result<editor_document, text>
    if not editor_leaf(name) then return Result.Error("invalid_name") end if
    let admitted = inspect_rooted_directory(directory)
    if admitted.is_error() then return Result.Error("invalid_directory") end if
    let root = admitted.unwrap()
    return Result.Ok(editor_document {
        directory: root.path, identity: root.identity, name: name,
        content: "", baseline: "", digest: "", has_baseline: false, uncertain: false
    })
end fn

pub fn open_editor_document(directory: text, name: text) -> Result<editor_document, text>
    let selected = new_editor_document(directory, name)
    if selected.is_error() then return Result.Error(selected.unwrap_error()) end if
    let mut doc = selected.unwrap()
    let found = read_verified_rooted_snapshot(doc.directory, doc.identity, doc.name, 1048576)
    if found.is_error() then return Result.Error("read_failed") end if
    let file = found.unwrap()
    if not editor_bytes(file.content) then return Result.Error("invalid_text") end if
    doc.content = from_bytes(file.content)
    doc.baseline = doc.content
    doc.digest = file.sha256
    doc.has_baseline = true
    return Result.Ok(doc)
end fn

# Assigning one record to another can alias its fields. Rebuild a fresh
# value so a later edit or save cannot change an earlier snapshot.
fn editor_copy(doc: editor_document) -> editor_document
    return editor_document {
        directory: doc.directory, identity: doc.identity, name: doc.name,
        content: doc.content, baseline: doc.baseline, digest: doc.digest,
        has_baseline: doc.has_baseline, uncertain: doc.uncertain
    }
end fn

pub fn edit_document(document: editor_document, content: text) -> Result<editor_document, text>
    if content.len() > 1048576 then return Result.Error("too_large") end if
    if not editor_bytes(to_bytes(content)) then return Result.Error("invalid_text") end if
    let mut next_doc = editor_copy(document)
    next_doc.content = content
    return Result.Ok(next_doc)
end fn

pub fn editor_dirty(document: editor_document) -> bool
    return document.uncertain or not document.has_baseline or document.content != document.baseline
end fn

fn editor_root_current(doc: editor_document) -> bool
    if not editor_leaf(doc.name) or doc.identity == "" then return false end if
    let current = inspect_rooted_directory(doc.directory)
    if current.is_error() then return false end if
    let root = current.unwrap()
    return root.path == doc.directory and root.identity == doc.identity
end fn

fn editor_path(doc: editor_document) -> text
    if doc.directory == "/" then return "/" + doc.name end if
    return doc.directory + "/" + doc.name
end fn

# "new" describes a draft. Only publication can prove exclusive creation.
pub fn editor_disk_state(document: editor_document) -> text
    if document.uncertain then return "outcome_unknown" end if
    if not editor_root_current(document) then return "unavailable" end if
    if not document.has_baseline then
        if exists(editor_path(document)) then return "changed" end if
        return "new"
    end if
    let observed = read_verified_rooted_snapshot(document.directory, document.identity, document.name, 1048576)
    if observed.is_error() then return "unavailable" end if
    if observed.unwrap().sha256 != document.digest then return "changed" end if
    return "current"
end fn

fn editor_refusal(doc: editor_document, status: text) -> editor_save
    let mut retained = editor_copy(doc)
    if status == "outcome_unknown" then retained.uncertain = true end if
    return editor_save { status: status, document: retained }
end fn

fn editor_failure(doc: editor_document, reason: text) -> editor_save
    if reason == "file.write_bytes_durable: destination already exists" or
       reason == "file.replace_rooted_snapshot: content changed" then
        return editor_refusal(doc, "changed")
    end if
    if reason == "file.replace_rooted_snapshot: destination is busy" then
        return editor_refusal(doc, "busy")
    end if
    if reason == "file.write_bytes_durable: publication durability uncertain" or
       reason == "file.replace_rooted_snapshot: publication durability uncertain" then
        return editor_refusal(doc, "outcome_unknown")
    end if
    return editor_refusal(doc, "write_failed")
end fn

pub fn save_editor_document(document: editor_document) -> editor_save
    if document.uncertain then return editor_refusal(document, "outcome_unknown") end if
    if not editor_root_current(document) then return editor_refusal(document, "unavailable") end if
    if document.content.len() > 1048576 then return editor_refusal(document, "too_large") end if
    let data = to_bytes(document.content)
    if not editor_bytes(data) then return editor_refusal(document, "invalid_text") end if
    let hashed = sha256_hex(data)
    if hashed.is_error() then return editor_refusal(document, "digest_failed") end if
    let expected = hashed.unwrap()
    if document.has_baseline then
        if document.baseline.len() > 1048576 or document.digest == "" then
            return editor_refusal(document, "invalid_baseline")
        end if
        let prior = sha256_hex(to_bytes(document.baseline))
        if prior.unwrap_or("") != document.digest then return editor_refusal(document, "invalid_baseline") end if
        if not editor_dirty(document) then
            let state = editor_disk_state(document)
            if state == "current" then return editor_refusal(document, "unchanged") end if
            return editor_refusal(document, state)
        end if
        let replaced = replace_verified_rooted_snapshot(document.directory, document.identity, document.name, document.digest, data, 1048576)
        if replaced.is_error() then return editor_failure(document, replaced.unwrap_error()) end if
        if replaced.unwrap() != expected then return editor_refusal(document, "outcome_unknown") end if
    else
        if document.digest != "" or document.baseline != "" then return editor_refusal(document, "invalid_baseline") end if
        # The host keeps the admitted parent and its ancestry stable.
        let created = write_bytes_durable(editor_path(document), data, false)
        if created.is_error() then return editor_failure(document, created.unwrap_error()) end if
        if not created.unwrap() then return editor_refusal(document, "outcome_unknown") end if
    end if
    let observed = read_verified_rooted_snapshot(document.directory, document.identity, document.name, 1048576)
    if observed.is_error() then return editor_refusal(document, "outcome_unknown") end if
    if observed.unwrap().sha256 != expected then return editor_refusal(document, "outcome_unknown") end if
    let mut saved = editor_copy(document)
    saved.baseline = document.content
    saved.digest = expected
    saved.has_baseline = true
    return editor_save { status: "saved", document: saved }
end fn
