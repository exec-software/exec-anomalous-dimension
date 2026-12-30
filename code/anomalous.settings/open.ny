# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.settings

import nil.std.core
import nil.std.io
import nil.std.text

# Hosted model. The trusted host owns one store and binds each client to
# one exact scope and classification. No field here proves OS authority.
pub struct settings_scope
    package_id: text
    module_id: text
    context_id: text
end struct

pub struct setting_value
    kind: text
    content: text
    quantity: i64
    enabled: bool
end struct

pub struct setting_result
    status: text
    version: i64
    label: text
    setting: setting_value
end struct

struct settings_binding
    scope: settings_scope
    label: text
    access: text
    property_name: text
    generation: i64
end struct

struct settings_row
    scope: settings_scope
    property_name: text
    label: text
    version: i64
    setting: setting_value
end struct

pub class settings_store
    rows: array<settings_row>
    bindings: array<settings_binding>
    directory: text
    portable: bool
    lock_id: i64
    digest: text
    closed: bool
end class

pub struct settings_session
    owner: settings_store
    slot: i32
    generation: i64
end struct

pub fn new_settings_store() -> settings_store
    let rows: array<settings_row> = []
    let bindings: array<settings_binding> = []
    return settings_store {
        rows: rows, bindings: bindings, directory: "", portable: false, lock_id: 0, digest: "", closed: false
    }
end fn

# One host serializes all access. A closed or uncertain store stays closed.
fn store_live(store: settings_store) -> bool
    if store.closed then return false end if
    if store.directory == "" then return true end if
    return store.lock_id > 0 and file_lock_is_held(store.lock_id).unwrap_or(false)
end fn

pub fn close_settings_store(store: settings_store) -> Result<bool, text>
    let mut held = store
    held.closed = true
    if held.lock_id == 0 then return Result.Ok(true) end if
    if not release_file_lock(held.lock_id).unwrap_or(false) then
        return Result.Error("lock_release_failed")
    end if
    held.lock_id = 0
    return Result.Ok(true)
end fn

# Only the trusted Linux host sees paths. Scope identifiers never form one.
fn load_rows(store: settings_store, create: bool) -> Result<bool, text>
    let file = store.directory + "/settings.bin"
    let mut held = store
    if create then
        let initial = encode_settings(store.rows)
        if initial.is_error() then return Result.Error("encode_failed") end if
        let created = write_bytes_durable(file, initial.unwrap(), false)
        if created.is_error() then
            # Only the documented no-clobber error proves nothing was written.
            if created.unwrap_error() == "file.write_bytes_durable: destination already exists" then
                return Result.Error("already_exists")
            end if
            return Result.Error("create_uncertain")
        end if
        if not created.unwrap() then return Result.Error("create_uncertain") end if
    end if
    if not is_private_regular_file(file).unwrap_or(false) then return Result.Error("invalid_file") end if
    let data = read_regular_bytes(file, 262144)
    if data.is_error() then return Result.Error("read_failed") end if
    let rows = decode_settings(data.unwrap(), store.portable)
    if rows.is_error() then return Result.Error("invalid_snapshot") end if
    let digest = sha256_hex(data.unwrap())
    if digest.is_error() then return Result.Error("digest_failed") end if
    held.rows = rows.unwrap()
    held.digest = digest.unwrap()
    return Result.Ok(true)
end fn

pub struct settings_open_result
    status: text
    store: settings_store
end struct

fn open_failed(reason: text) -> settings_open_result
    let mut inert = new_settings_store()
    inert.closed = true
    return settings_open_result { status: reason, store: inert }
end fn

# Creation is exclusive. Reopening never resets missing or unreadable data.
# The lock file survives close and can be reused after a crash.
pub fn open_persistent_settings(directory: text, create: bool) -> settings_open_result
    return open_snapshot(directory, create, false)
end fn

# Native text cannot represent embedded NUL. Use the same profile on
# both sides when a store moves between the interpreter and a native host.
pub fn open_portable_settings(directory: text, create: bool) -> settings_open_result
    return open_snapshot(directory, create, true)
end fn

fn open_snapshot(directory: text, create: bool, portable: bool) -> settings_open_result
    if not is_absolute(directory) or not is_private_directory(directory).unwrap_or(false) then
        return open_failed("invalid_directory")
    end if
    let lock_file = directory + "/settings.lock"
    let mut acquired = acquire_file_lock(lock_file, false)
    if acquired.is_error() and create then acquired = acquire_file_lock(lock_file, true) end if
    if acquired.is_error() then return open_failed("lock_unavailable") end if
    let mut store = new_settings_store()
    store.directory = directory
    store.portable = portable
    store.lock_id = acquired.unwrap()
    let opened = load_rows(store, create)
    if opened.is_error() then
        if close_settings_store(store).is_error() then return open_failed("lock_release_failed") end if
        return open_failed(opened.unwrap_error())
    end if
    return settings_open_result { status: "ok", store: store }
end fn

# The directory and lock pathname must stay under the trusted host's
# control. A live token alone does not inspect the lock pathname.
fn storage_current(store: settings_store) -> bool
    if not store_live(store) then return false end if
    if store.directory == "" then return true end if
    let file = store.directory + "/settings.bin"
    if is_private_directory(store.directory).unwrap_or(false) and
       is_private_regular_file(store.directory + "/settings.lock").unwrap_or(false) and
       is_private_regular_file(file).unwrap_or(false) then
        let current = read_regular_bytes(file, 262144)
        if current.is_ok() and sha256_hex(current.unwrap()).unwrap_or("") == store.digest then
            return true
        end if
    end if
    # Terminal even if the files are subsequently restored. The host must
    # still close to release the token before investigating or reopening.
    let mut held = store
    held.closed = true
    return false
end fn

# Prepare a complete candidate before publishing. Unexpected replacement,
# failed publication or uncertain directory sync requires a new store.
fn persist_row(store: settings_store, index: i32, row: settings_row) -> text
    let candidate: array<settings_row> = []
    let mut i: i32 = 0
    while i < store.rows.len()
        if i == index then
            candidate.push(row)
        else
            candidate.push(store.rows[i])
        end if
        i = i + 1
    end while
    if index < 0 then candidate.push(row) end if
    let encoded = encode_settings(candidate)
    if encoded.is_error() then return "encode_failed" end if
    let digest = sha256_hex(encoded.unwrap())
    if digest.is_error() then return "encode_failed" end if
    let mut held = store
    let file = store.directory + "/settings.bin"
    if not storage_current(store) then return "storage_changed" end if
    if not write_bytes_durable(file, encoded.unwrap(), true).unwrap_or(false) then
        held.closed = true
        return "uncertain"
    end if
    held.digest = digest.unwrap()
    return "ok"
end fn

# Identifiers are compared field by field. Dotted package names are
# ordinary identifiers. No traversal, wildcards or case folding.
fn valid_id(name: text) -> bool
    if name.len() == 0 or name.len() > 64 then return false end if
    let mut dot = true
    let mut i: i32 = 0
    while i < name.len()
        let ch = name.substr(i, 1)
        if ch == "." then
            if dot then return false end if
            dot = true
        else
            if not ((ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or
                    (ch >= "0" and ch <= "9") or ch == "_" or ch == "-") then
                return false
            end if
            dot = false
        end if
        i = i + 1
    end while
    return not dot
end fn

# Host-only provisioning in the model. Invalid or exhausted bindings
# yield an inert session. Slot reuse advances the generation.
pub fn bind_settings(store: settings_store, scope: settings_scope, label: text, access: text) -> settings_session
    return bind_scope(store, scope, label, "", access)
end fn

# An empty name can never turn this narrower entry point into a broad one.
pub fn bind_setting(store: settings_store, scope: settings_scope, label: text,
                    property_name: text, access: text) -> settings_session
    if not valid_id(property_name) then
        return settings_session { owner: store, slot: -1, generation: 0 }
    end if
    return bind_scope(store, scope, label, property_name, access)
end fn

fn bind_scope(store: settings_store, scope: settings_scope, label: text,
              property_name: text, access: text) -> settings_session
    let denied = settings_session { owner: store, slot: -1, generation: 0 }
    if not store_live(store) then return denied end if
    if access != "read" and access != "read_write" then return denied end if
    if not valid_id(scope.package_id) or not valid_id(scope.module_id) or
       not valid_id(scope.context_id) or not valid_id(label) then return denied end if

    let mut slot: i32 = 0
    let mut generation: i64 = 1
    while slot < store.bindings.len()
        let previous = store.bindings[slot]
        if previous.access == "" and previous.generation < 9223372036854775807 then
            generation = previous.generation + 1
            break
        end if
        slot = slot + 1
    end while
    if slot >= 16 then return denied end if
    let bound = settings_scope {
        package_id: scope.package_id, module_id: scope.module_id, context_id: scope.context_id
    }
    let binding = settings_binding { scope: bound, label: label, access: access,
                                     property_name: property_name, generation: generation }
    if slot == store.bindings.len() then
        store.bindings.push(binding)
    else
        store.bindings[slot] = binding
    end if
    return settings_session { owner: store, slot: slot, generation: generation }
end fn

fn live(session: settings_session) -> bool
    if not store_live(session.owner) then return false end if
    if session.slot < 0 or session.slot >= session.owner.bindings.len() then return false end if
    let binding = session.owner.bindings[session.slot]
    return session.generation > 0 and session.generation == binding.generation and
           (binding.access == "read" or binding.access == "read_write")
end fn

# Host preflight for publishing a companion object. A successful observation
# never reserves a write. Publication checks storage and the version again.
pub fn settings_current(session: settings_session) -> bool
    return live(session) and storage_current(session.owner)
end fn

pub fn close_settings(session: settings_session)
    if not live(session) then return end if
    let binding = session.owner.bindings[session.slot]
    session.owner.bindings[session.slot] = settings_binding {
        scope: binding.scope, label: binding.label, access: "", property_name: "", generation: binding.generation
    }
end fn

pub fn text_setting(content: text) -> setting_value
    return setting_value { kind: "text", content: content, quantity: 0, enabled: false }
end fn

pub fn integer_setting(quantity: i64) -> setting_value
    return setting_value { kind: "integer", content: "", quantity: quantity, enabled: false }
end fn

pub fn boolean_setting(enabled: bool) -> setting_value
    return setting_value { kind: "boolean", content: "", quantity: 0, enabled: enabled }
end fn

fn valid_value(setting: setting_value) -> bool
    if setting.kind == "text" then
        return setting.content.len() <= 256 and setting.quantity == 0 and not setting.enabled
    end if
    if setting.kind == "integer" then return setting.content == "" and not setting.enabled end if
    return setting.kind == "boolean" and setting.content == "" and setting.quantity == 0
end fn

# Fresh values isolate the retained record from incoming and returned data.
fn snapshot(setting: setting_value) -> setting_value
    return setting_value {
        kind: setting.kind, content: setting.content, quantity: setting.quantity, enabled: setting.enabled
    }
end fn

fn failure(status: text) -> setting_result
    let empty = setting_value { kind: "", content: "", quantity: 0, enabled: false }
    return setting_result { status: status, version: 0, label: "", setting: empty }
end fn

fn success(row: settings_row) -> setting_result
    return setting_result { status: "ok", version: row.version, label: row.label, setting: snapshot(row.setting) }
end fn

fn locate(store: settings_store, scope: settings_scope, property_name: text) -> i32
    let mut i: i32 = 0
    while i < store.rows.len()
        let row = store.rows[i]
        if row.property_name == property_name and row.scope.package_id == scope.package_id and
           row.scope.module_id == scope.module_id and row.scope.context_id == scope.context_id then
            return i
        end if
        i = i + 1
    end while
    return -1
end fn

pub fn read_setting(session: settings_session, property_name: text) -> setting_result
    if not live(session) then return failure("denied") end if
    let binding = session.owner.bindings[session.slot]
    if binding.property_name != "" and binding.property_name != property_name then return failure("denied") end if
    if not valid_id(property_name) then return failure("invalid") end if
    if not storage_current(session.owner) then return failure("storage_changed") end if
    let index = locate(session.owner, binding.scope, property_name)
    if index < 0 then return failure("missing") end if
    let row = session.owner.rows[index]
    if row.label != binding.label then return failure("denied") end if
    return success(row)
end fn

# Version zero requests creation only. Every other write must match
# the last observed version. A failed publication can be uncertain on disk.
# Never acknowledge it or allow the stale in-memory store to continue.
pub fn write_setting(session: settings_session, property_name: text, setting: setting_value, expected_version: i64) -> setting_result
    if not live(session) then return failure("denied") end if
    let binding = session.owner.bindings[session.slot]
    if binding.access != "read_write" then return failure("denied") end if
    if binding.property_name != "" and binding.property_name != property_name then return failure("denied") end if
    if not valid_id(property_name) or expected_version < 0 or not valid_value(setting) then
        return failure("invalid")
    end if
    if session.owner.portable then
        let mut i: i64 = 0
        while i < setting.content.len()
            if byte_at(setting.content, i) == 0 then return failure("invalid") end if
            i = i + 1
        end while
    end if
    let index = locate(session.owner, binding.scope, property_name)
    if index < 0 then
        if expected_version != 0 then return failure("conflict") end if
        if session.owner.rows.len() >= 64 then return failure("full") end if
    else
        let previous = session.owner.rows[index]
        if previous.label != binding.label then return failure("denied") end if
        if previous.version != expected_version then return failure("conflict") end if
        if previous.setting.kind != setting.kind then return failure("type_mismatch") end if
        if previous.version == 9223372036854775807 then return failure("exhausted") end if
    end if
    let row = settings_row {
        scope: binding.scope, property_name: property_name, label: binding.label,
        version: expected_version + 1, setting: snapshot(setting)
    }
    if session.owner.directory != "" then
        let status = persist_row(session.owner, index, row)
        if status != "ok" then return failure(status) end if
    end if
    if index < 0 then
        session.owner.rows.push(row)
    else
        session.owner.rows[index] = row
    end if
    return success(row)
end fn

# ADKS1: magic, one-byte row count, then eight fields per row. Each field
# has a little-endian u16 byte length. Text stays byte-exact, including NUL.
# The final 64 ASCII hex digits cover all preceding bytes. This checksum
# detects accidental changes. Anyone who can replace the file can rewrite it.
fn valid_settings_snapshot(rows: array<settings_row>) -> bool
    if rows.len() > 64 then return false end if
    let seen = new_settings_store()
    for row in rows
        if not valid_id(row.scope.package_id) or not valid_id(row.scope.module_id) or
           not valid_id(row.scope.context_id) or not valid_id(row.property_name) or
           not valid_id(row.label) or row.version < 1 or not valid_value(row.setting) then
            return false
        end if
        if locate(seen, row.scope, row.property_name) >= 0 then return false end if
        seen.rows.push(row)
    end for
    return true
end fn

fn append_settings_bytes(data: array<u8>, value: text)
    let mut i: i32 = 0
    while i < value.len()
        data.push(byte_at(value, i as i64) as u8)
        i = i + 1
    end while
end fn

fn encode_settings(rows: array<settings_row>) -> Result<array<u8>, text>
    if not valid_settings_snapshot(rows) then return Result.Error("invalid settings snapshot") end if
    let mut data: array<u8> = []
    append_settings_bytes(data, "ADKS1")
    data.push(rows.len() as u8)
    for row in rows
        let mut payload = row.setting.content
        if row.setting.kind == "integer" then payload = Convert.i64_to_text(row.setting.quantity) end if
        if row.setting.kind == "boolean" then payload = Convert.bool_to_text(row.setting.enabled) end if
        let fields: array<text> = [
            row.scope.package_id, row.scope.module_id, row.scope.context_id,
            row.property_name, row.label, Convert.i64_to_text(row.version), row.setting.kind, payload
        ]
        for item in fields
            data.push((item.len() mod 256) as u8)
            data.push((item.len() / 256) as u8)
            append_settings_bytes(data, item)
        end for
    end for
    if data.len() + 64 > 262144 then return Result.Error("settings snapshot too large") end if
    let digest = sha256_hex(data)
    if digest.is_error() then return Result.Error(digest.unwrap_error()) end if
    append_settings_bytes(data, digest.unwrap())
    return Result.Ok(data)
end fn

fn saved_integer(value: text) -> Result<i64, text>
    let parsed = Convert.try_to_i64(value)
    if parsed.is_error() then return Result.Error("invalid saved integer") end if
    if Convert.i64_to_text(parsed.unwrap()) != value then return Result.Error("invalid saved integer") end if
    return parsed
end fn

fn saved_setting(kind: text, payload: text) -> Result<setting_value, text>
    if kind == "text" then return Result.Ok(text_setting(payload)) end if
    if kind == "boolean" and (payload == "true" or payload == "false") then
        return Result.Ok(boolean_setting(payload == "true"))
    end if
    if kind == "integer" then
        let number = saved_integer(payload)
        if number.is_error() then return Result.Error(number.unwrap_error()) end if
        return Result.Ok(integer_setting(number.unwrap()))
    end if
    return Result.Error("invalid saved setting")
end fn

# Compare the fixed header and checksum as bytes. Even an empty snapshot
# has a zero count and the length prefixes are binary on every runtime.
fn matches_bytes(data: array<u8>, start: i32, expected: text) -> bool
    if start < 0 or start + expected.len() > data.len() then return false end if
    let mut i: i32 = 0
    while i < expected.len()
        if (data[start + i] as i64) != byte_at(expected, i as i64) then return false end if
        i = i + 1
    end while
    return true
end fn

fn decode_settings(data: array<u8>, portable: bool) -> Result<array<settings_row>, text>
    if data.len() < 70 or data.len() > 262144 then return Result.Error("invalid settings size") end if
    if not matches_bytes(data, 0, "ADKS1") then return Result.Error("unknown settings format") end if
    let count = data[5] as i32
    if count > 64 then return Result.Error("too many settings") end if
    let limit = data.len() - 64
    let mut body: array<u8> = []
    let mut pos: i32 = 0
    while pos < limit
        body.push(data[pos])
        pos = pos + 1
    end while
    let digest = sha256_hex(body)
    if digest.is_error() then return Result.Error(digest.unwrap_error()) end if
    if not matches_bytes(data, limit, digest.unwrap()) then return Result.Error("settings checksum mismatch") end if

    let mut rows: array<settings_row> = []
    pos = 6
    while rows.len() < count
        let mut fields: array<text> = []
        while fields.len() < 8
            if pos + 2 > limit then return Result.Error("truncated settings field") end if
            let width = (data[pos] as i32) + 256 * (data[pos + 1] as i32)
            pos = pos + 2
            if width > 256 or pos + width > limit then return Result.Error("invalid settings field length") end if
            # Only legacy interpreter text payloads may contain a zero byte.
            # Validate before converting, since native from_bytes would abort.
            let allow_zero = not portable and fields.len() == 7 and fields[6] == "text"
            let bytes: array<u8> = []
            let stop = pos + width
            while pos < stop
                let octet = data[pos]
                if not allow_zero and (octet as i32) == 0 then return Result.Error("invalid settings text") end if
                bytes.push(octet)
                pos = pos + 1
            end while
            fields.push(from_bytes(bytes))
        end while
        let version = saved_integer(fields[5])
        let setting = saved_setting(fields[6], fields[7])
        if version.is_error() or setting.is_error() then return Result.Error("invalid settings row") end if
        let scope = settings_scope { package_id: fields[0], module_id: fields[1], context_id: fields[2] }
        rows.push(settings_row {
            scope: scope, property_name: fields[3], label: fields[4],
            version: version.unwrap(), setting: setting.unwrap()
        })
    end while
    if pos != limit or not valid_settings_snapshot(rows) then return Result.Error("invalid settings snapshot") end if
    return Result.Ok(rows)
end fn
