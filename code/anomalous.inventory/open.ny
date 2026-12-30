# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.inventory

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.text
import anomalous.application
import anomalous.desk
import anomalous.reactor
import anomalous.admission

# The trusted host resolves objects, verifies provenance and supplies
# these observations. A declaration cannot nominate an executable.
pub struct inventory_edition
    package_id: text
    package_version: text
    store_id: text
    object_id: text
    object_version: i64
    artifact_sha256: text
    declaration: text
end struct

pub struct inventory_record
    package_id: text
    package_version: text
    store_id: text
    object_id: text
    object_version: i64
    artifact_sha256: text
    declaration_sha256: text
end struct

pub struct inventory_snapshot
    scope_id: text
    revision: i64
    digest: text
    entries: array<inventory_record>
end struct

# Host-private, serialized on one thread. No live package or permission
# is recovered from the persisted snapshot.
pub class host_inventory
    directory: text
    lock_id: i64
    closed: bool
    snapshot: inventory_snapshot
    encoded: text
    catalogue: reactor_catalogue
end class

pub struct inventory_open_result
    status: text
    host: host_inventory
end struct

fn octets(value: text) -> array<u8>
    let data: array<u8> = []
    let mut i: i64 = 0
    while i < value.len()
        data.push(byte_at(value, i) as u8)
        i = i + 1
    end while
    return data
end fn

fn checksum(value: text) -> text
    return sha256_hex(octets(value)).unwrap_or("")
end fn

fn matches_field(value: text, pattern: text) -> bool
    let found = full_match(compile_pattern(pattern).unwrap(), value)
    if found.is_error() then return false end if
    return found.unwrap().is_some()
end fn

fn valid_key(value: text) -> bool
    return value.len() <= 64 and matches_field(value, "[a-z][a-z0-9_-]*([.][a-z][a-z0-9_-]*)*")
end fn

fn valid_hash(value: text) -> bool
    return value.len() == 64 and matches_field(value, "[a-f0-9]+")
end fn

fn valid_version(value: text) -> bool
    if value.len() > 512 or is_blank(value) then return false end if
    let mut i: i64 = 0
    while i < value.len()
        let ch = byte_at(value, i)
        if ch < 32 or ch == 127 then return false end if
        i = i + 1
    end while
    return true
end fn

fn valid_record(row: inventory_record) -> bool
    return valid_key(row.package_id) and contains(row.package_id, ".") and valid_key(row.store_id) and
        valid_key(row.object_id) and row.object_version > 0 and valid_hash(row.artifact_sha256) and
        valid_hash(row.declaration_sha256) and valid_version(row.package_version)
end fn

fn same_object(a: inventory_record, b: inventory_record) -> bool
    return a.store_id == b.store_id and a.object_id == b.object_id
end fn

fn line_for(row: inventory_record) -> text
    return row.package_id + "\t" + row.package_version + "\t" + row.store_id + "\t" + row.object_id +
        "\t" + Convert.i64_to_text(row.object_version) + "\t" + row.artifact_sha256 + "\t" + row.declaration_sha256
end fn

# The parent digest binds an approval to the inventory it would replace.
# A private storage checksum cannot establish publisher identity.
fn body_for(scope: text, revision: i64, parent: text, rows: array<inventory_record>) -> text
    let mut body = "ADKI1\t" + scope + "\t" + Convert.i64_to_text(revision) + "\t" + parent
    for row in rows
        body = body + "\n" + line_for(row)
    end for
    return body
end fn

fn distinct(rows: array<inventory_record>, row: inventory_record) -> bool
    for prior in rows
        if prior.package_id == row.package_id or same_object(prior, row) then return false end if
    end for
    return true
end fn

fn number(value: text) -> i64
    if value.len() > 19 then return -1 end if
    let parsed = Convert.try_to_i64(value).unwrap_or(-1)
    if Convert.i64_to_text(parsed) != value then return -1 end if
    return parsed
end fn

fn decode_inventory(source: text, scope: text) -> Result<inventory_snapshot, text>
    let lines = split_n(source, "\n", 35)
    let count = lines.length()
    if count < 2 or count > 34 then return Result.Error("invalid_snapshot") end if
    let header = split_n(lines.get(0).unwrap(), "\t", 5)
    if header.length() != 4 or header.get(0).unwrap() != "ADKI1" then return Result.Error("invalid_snapshot") end if
    if header.get(1).unwrap() != scope then return Result.Error("wrong_scope") end if
    let revision = number(header.get(2).unwrap())
    let parent = header.get(3).unwrap()
    if revision < 0 or (revision == 0 and (count != 2 or parent != "root")) or
       (revision > 0 and not valid_hash(parent)) then return Result.Error("invalid_snapshot") end if
    let rows: array<inventory_record> = []
    let mut i: i32 = 1
    while i < count - 1
        let fields = split_n(lines.get(i).unwrap(), "\t", 8)
        if fields.length() != 7 then return Result.Error("invalid_snapshot") end if
        let row = inventory_record { package_id: fields.get(0).unwrap(), package_version: fields.get(1).unwrap(),
            store_id: fields.get(2).unwrap(), object_id: fields.get(3).unwrap(), object_version: number(fields.get(4).unwrap()),
            artifact_sha256: fields.get(5).unwrap(), declaration_sha256: fields.get(6).unwrap() }
        if not valid_record(row) or not distinct(rows, row) then return Result.Error("invalid_snapshot") end if
        rows.push(row)
        i = i + 1
    end while
    let body = body_for(scope, revision, parent, rows)
    let digest = checksum(body)
    if digest == "" or body + "\n" + digest != source then return Result.Error("invalid_snapshot") end if
    return Result.Ok(inventory_snapshot { scope_id: scope, revision: revision, digest: digest, entries: rows })
end fn

# Reject NUL before converting to native text. All 32-entry snapshots
# fit below 32 KiB, including the largest supported package versions.
fn read_snapshot(directory: text) -> text
    let path = directory + "/inventory.bin"
    if not is_private_directory(directory).unwrap_or(false) or
       not is_private_regular_file(directory + "/inventory.lock").unwrap_or(false) or
       not is_private_regular_file(path).unwrap_or(false) then return "" end if
    let bytes = read_regular_bytes(path, 32768)
    if bytes.is_error() then return "" end if
    let data = bytes.unwrap()
    for value in data
        if (value as i32) == 0 then return "" end if
    end for
    return from_bytes(data)
end fn

fn invalidate(host: host_inventory)
    let mut held = host
    close_catalogue(held.catalogue)
    held.closed = true
end fn

pub fn close_inventory(host: host_inventory) -> Result<bool, text>
    invalidate(host)
    let mut held = host
    if held.lock_id != 0 then
        if not release_file_lock(held.lock_id).unwrap_or(false) then return Result.Error("lock_release_failed") end if
        held.lock_id = 0
    end if
    return Result.Ok(true)
end fn

fn failed(host: host_inventory, reason: text) -> inventory_open_result
    let shut = close_inventory(host)
    if shut.is_error() then return inventory_open_result { status: shut.unwrap_error(), host: host } end if
    return inventory_open_result { status: reason, host: host }
end fn

pub fn open_inventory(directory: text, scope_id: text, create: bool) -> inventory_open_result
    let empty = inventory_snapshot { scope_id: scope_id, revision: 0, digest: "", entries: [] }
    let mut host = host_inventory { directory: directory, lock_id: 0, closed: true, snapshot: empty,
        encoded: "", catalogue: open_catalogue() }
    close_catalogue(host.catalogue)
    if not valid_key(scope_id) then return failed(host, "invalid_scope") end if
    if not is_absolute(directory) or not is_private_directory(directory).unwrap_or(false) then
        return failed(host, "invalid_directory")
    end if
    let lock = directory + "/inventory.lock"
    let mut token = acquire_file_lock(lock, false)
    if token.is_error() and create then token = acquire_file_lock(lock, true) end if
    if token.is_error() then return failed(host, "lock_unavailable") end if
    host.lock_id = token.unwrap()
    if create then
        let initial = body_for(scope_id, 0, "root", [])
        let digest = checksum(initial)
        if digest == "" then return failed(host, "digest_failed") end if
        let saved = write_bytes_durable(directory + "/inventory.bin", octets(initial + "\n" + digest), false)
        if saved.is_error() then
            if saved.unwrap_error() == "file.write_bytes_durable: destination already exists" then
                return failed(host, "already_exists")
            end if
            return failed(host, "create_uncertain")
        end if
        if not saved.unwrap() then return failed(host, "create_uncertain") end if
    end if
    let source = read_snapshot(directory)
    let decoded = decode_inventory(source, scope_id)
    if decoded.is_error() then return failed(host, decoded.unwrap_error()) end if
    host.snapshot = decoded.unwrap()
    host.encoded = source
    host.closed = false
    return inventory_open_result { status: "ok", host: host }
end fn

fn live(host: host_inventory) -> bool
    if host.closed then return false end if
    if not file_lock_is_held(host.lock_id).unwrap_or(false) or read_snapshot(host.directory) != host.encoded then
        invalidate(host)
        return false
    end if
    return true
end fn

pub fn inspect_inventory(host: host_inventory) -> Result<inventory_snapshot, text>
    if not live(host) then return Result.Error("inventory_unavailable") end if
    let rows: array<inventory_record> = []
    for row in host.snapshot.entries
        rows.push(inventory_record { package_id: row.package_id, package_version: row.package_version,
            store_id: row.store_id, object_id: row.object_id, object_version: row.object_version,
            artifact_sha256: row.artifact_sha256, declaration_sha256: row.declaration_sha256 })
    end for
    return Result.Ok(inventory_snapshot { scope_id: host.snapshot.scope_id, revision: host.snapshot.revision,
        digest: host.snapshot.digest, entries: rows })
end fn

fn measure(edition: inventory_edition) -> inventory_record
    let mut digest = ""
    if edition.declaration.len() > 0 and edition.declaration.len() <= 65536 then
        digest = checksum(edition.declaration)
    end if
    return inventory_record { package_id: edition.package_id, package_version: edition.package_version,
        store_id: edition.store_id, object_id: edition.object_id, object_version: edition.object_version,
        artifact_sha256: edition.artifact_sha256, declaration_sha256: digest }
end fn

fn as_package(edition: inventory_edition, generation: text) -> reactor_package
    return reactor_package { package_id: edition.package_id, package_version: edition.package_version,
        generation: generation, declaration: edition.declaration }
end fn

# Build the whole private menu before publication. Include headless IDs in
# collision checks even though those modules have no placement command.
fn project_editions(editions: array<inventory_edition>, generation: text,
                    catalogue: reactor_catalogue) -> Result<bool, text>
    let names: array<text> = []
    for edition in editions
        let opened = open_application(edition.declaration)
        if opened.is_error() then return Result.Error("invalid_declaration") end if
        let app = opened.unwrap()
        if text_value(object_get(app, "id").unwrap().unwrap()).unwrap() != edition.package_id or
           text_value(object_get(app, "version").unwrap().unwrap()).unwrap() != edition.package_version then
            return Result.Error("edition_mismatch")
        end if
        let blocks = object_get(app, "modules").unwrap().unwrap()
        let mut cards = false
        let mut i: i64 = 0
        while i < nil.std.nildata::size(blocks).unwrap()
            let block = array_get(blocks, i).unwrap().unwrap()
            let name = text_value(object_get(block, "id").unwrap().unwrap()).unwrap()
            for previous in names
                if previous == name then return Result.Error("duplicate_module") end if
            end for
            names.push(name)
            let surface = object_get(block, "kind").unwrap()
            if surface.is_some() and text_value(surface.unwrap()).unwrap_or("") == "card" then cards = true end if
            i = i + 1
        end while
        if cards then
            let added = register_application(catalogue, as_package(edition, generation))
            if added.is_error() then return Result.Error(added.unwrap_error()) end if
        end if
    end for
    return Result.Ok(true)
end fn

fn stage_inventory(host: host_inventory, expected_revision: i64, editions: array<inventory_edition>,
                   catalogue: reactor_catalogue) -> Result<inventory_snapshot, text>
    if not live(host) then return Result.Error("inventory_unavailable") end if
    let current = host.snapshot
    if expected_revision != current.revision then return Result.Error("conflict") end if
    if current.revision == 9223372036854775807 then return Result.Error("exhausted") end if
    if editions.len() > 32 then return Result.Error("full") end if
    let rows: array<inventory_record> = []
    for edition in editions
        let row = measure(edition)
        if not valid_record(row) then return Result.Error("invalid_edition") end if
        if not distinct(rows, row) then return Result.Error("duplicate_edition") end if
        for previous in current.entries
            if same_object(previous, row) and (row.object_version < previous.object_version or
               (row.object_version == previous.object_version and line_for(row) != line_for(previous))) then
                return Result.Error("object_version_conflict")
            end if
        end for
        rows.push(row)
    end for
    let version = current.revision + 1
    let digest = checksum(body_for(current.scope_id, version, current.digest, rows))
    if digest == "" then return Result.Error("digest_failed") end if
    let projected = project_editions(editions, digest, catalogue)
    if projected.is_error() then return Result.Error(projected.unwrap_error()) end if
    return Result.Ok(inventory_snapshot { scope_id: current.scope_id, revision: version, digest: digest, entries: rows })
end fn

pub fn plan_inventory(host: host_inventory, expected_revision: i64,
                      editions: array<inventory_edition>) -> Result<inventory_snapshot, text>
    let scratch = open_catalogue()
    let plan = stage_inventory(host, expected_revision, editions, scratch)
    close_catalogue(scratch)
    return plan
end fn

# Recompute from fresh verification after an independent host decision.
# A digest identifies the approved transition. It is not a credential.
pub fn activate_inventory(host: host_inventory, expected_revision: i64, approved_digest: text,
                          editions: array<inventory_edition>) -> Result<i64, text>
    let catalogue = open_catalogue()
    let result = stage_inventory(host, expected_revision, editions, catalogue)
    if result.is_error() then return Result.Error(result.unwrap_error()) end if
    let candidate = result.unwrap()
    if approved_digest != candidate.digest then return Result.Error("approval_mismatch") end if
    let encoded = body_for(candidate.scope_id, candidate.revision, host.snapshot.digest, candidate.entries) +
        "\n" + candidate.digest
    if not live(host) then return Result.Error("inventory_unavailable") end if
    if not write_bytes_durable(host.directory + "/inventory.bin", octets(encoded), true).unwrap_or(false) then
        invalidate(host)
        return Result.Error("uncertain")
    end if
    let mut held = host
    close_catalogue(held.catalogue)
    held.snapshot = candidate
    held.encoded = encoded
    held.catalogue = catalogue
    return Result.Ok(candidate.revision)
end fn

fn verified(row: inventory_record, edition: inventory_edition) -> bool
    let observed = measure(edition)
    return valid_record(observed) and line_for(row) == line_for(observed)
end fn

pub fn restore_inventory(host: host_inventory, editions: array<inventory_edition>) -> Result<bool, text>
    if not live(host) then return Result.Error("inventory_unavailable") end if
    close_catalogue(host.catalogue)
    let rows = host.snapshot.entries
    if editions.len() != rows.len() then return Result.Error("incomplete_inventory") end if
    let mut i: i64 = 0
    for edition in editions
        if not verified(rows[i], edition) then return Result.Error("edition_mismatch") end if
        i = i + 1
    end for
    let catalogue = open_catalogue()
    let ready = project_editions(editions, host.snapshot.digest, catalogue)
    if ready.is_error() then return Result.Error(ready.unwrap_error()) end if
    if not live(host) then return Result.Error("inventory_unavailable") end if
    let mut held = host
    held.catalogue = catalogue
    return Result.Ok(true)
end fn

pub fn inventory_palette(host: host_inventory, target: reactor_target) -> reactor_palette
    if not live(host) then close_catalogue(host.catalogue) end if
    return open_palette(host.catalogue, target)
end fn

# Recheck the selected package at the point of use, including a headless
# module. A mismatch retires every palette, pending fresh verification.
pub fn inventory_package(host: host_inventory, current: inventory_edition) -> Result<reactor_package, text>
    if not live(host) or not host.catalogue.active then return Result.Error("inventory_unavailable") end if
    for row in host.snapshot.entries
        if row.package_id == current.package_id and verified(row, current) then
            return Result.Ok(as_package(current, host.snapshot.digest))
        end if
    end for
    close_catalogue(host.catalogue)
    return Result.Error("edition_mismatch")
end fn

# The catalogue object identifies one live verification, even if restoring
# exactly the same persistent snapshot. The provider's guest generation and
# the authenticated caller remain independent of this installation lifetime.
pub class inventory_session
    host: host_inventory
    verification: reactor_catalogue
    package_id: text
    binding: admission_session
end class

pub fn start_inventory_session(host: host_inventory, current: inventory_edition, subject: admission_subject,
                               generation: text, tag: text) -> inventory_session
    let binding = start_admission_session(subject, generation, tag)
    if inventory_package(host, current).is_error() then revoke_admission_session(binding) end if
    return inventory_session { host: host, verification: host.catalogue,
        package_id: current.package_id, binding: binding }
end fn

pub fn revoke_inventory_session(session: inventory_session) -> bool
    return revoke_admission_session(session.binding)
end fn

fn installed(session: inventory_session, current: inventory_edition) -> bool
    if not session.binding.active then return false end if
    if session.verification.active and session.package_id == current.package_id and
       inventory_package(session.host, current).is_ok() then return true end if
    revoke_inventory_session(session)
    return false
end fn

pub fn issue_inventory_admission(session: inventory_session, current: inventory_edition, rule: admission_rule,
                                 arguments: Value, now: i64, expires: i64) -> admission_request
    # The existing session API returns a closed, non-disclosing request
    # when the installation check has revoked the binding.
    installed(session, current)
    return issue_session_admission(session.binding, current.declaration, rule, arguments, now, expires)
end fn

pub fn consume_inventory_admission(session: inventory_session, current: inventory_edition,
                                   request: admission_request, generation: text, subject: admission_subject,
                                   module_id: text, verb_id: text, arguments: Value,
                                   now: i64, attended: bool) -> admission_receipt
    if not installed(session, current) then return admission_receipt { tag: "", sequence: 0, allowed: false } end if
    return consume_session_admission(session.binding, request, generation, current.declaration, subject,
        module_id, verb_id, arguments, now, attended)
end fn

pub fn check_inventory_receipt(session: inventory_session, current: inventory_edition, receipt: admission_receipt) -> bool
    return installed(session, current) and check_admission_receipt(session.binding, receipt)
end fn
