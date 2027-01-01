# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.permissions
import nil.std.core
import nil.std.text

# The host owns the stamp and the filtered records. Keep session handles,
# grant material, command arguments, paths and secret values out of labels.
pub struct permission_stamp
    audience_id: text
    session_id: text
    generation: i64
    revision: i64
end struct

pub struct permission_record
    id: text
    domain: text
    state: text
    subject: text
    purpose: text
    resource: text
    scope: text
    issued: i64
    expires: i64
end struct

# A navigation hint only. There is no approval, command or revocation token.
pub struct permission_link
    id: text
    destination: text
    generation: i64
    revision: i64
end struct

# Keep this class private to a serialized, trusted host. Never pass the
# object to an application or accept a replacement from a client.
pub class permission_view
    stamp: permission_stamp
    last_tick: i64
    active: bool
    rows: array<permission_record>
end class

pub struct permission_projection
    status: text
    view: permission_view
end struct

fn permission_id(value: text) -> bool
    if value.len() < 1 or value.len() > 128 then return false end if
    let mut i: i64 = 0
    while i < value.len()
        let b = byte_at(value, i)
        let letter = (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
        let separator = i > 0 and (b == 45 or b == 46 or b == 58 or b == 95)
        if not letter and not separator and (b < 48 or b > 57) then return false end if
        i = i + 1
    end while
    return true
end fn

# The old SDK's is_blank handles ASCII only. Decode once, accepting only
# complete Unicode scalars, and require more than spacing and format marks.
fn label_space(scalar: i64) -> bool
    return scalar == 32 or scalar == 160 or scalar == 5760 or
        (scalar >= 8192 and scalar <= 8205) or scalar == 8239 or
        scalar == 8287 or scalar == 8288 or scalar == 12288 or scalar == 65279
end fn

fn display_label(value: text, limit: i64) -> bool
    if value.len() == 0 or value.len() > limit then return false end if
    let mut visible = false
    let mut i: i64 = 0
    while i < value.len()
        let b = byte_at(value, i)
        i = i + 1
        let mut scalar = b
        if b >= 128 then
            if b < 194 or b > 244 then return false end if
            let mut extra: i64 = 1
            let mut minimum: i64 = 128
            scalar = b - 192
            if b >= 240 then
                scalar = b - 240
                extra = 3
                minimum = 65536
            else if b >= 224 then
                scalar = b - 224
                extra = 2
                minimum = 2048
            end if
            if extra > value.len() - i then return false end if
            while extra > 0
                let next_byte = byte_at(value, i)
                if next_byte < 128 or next_byte > 191 then return false end if
                scalar = scalar * 64 + next_byte - 128
                i = i + 1
                extra = extra - 1
            end while
            if scalar < minimum or scalar > 1114111 or
               (scalar >= 55296 and scalar <= 57343) then return false end if
        end if
        # Reject controls, line separators and bidirectional controls.
        if scalar < 32 or (scalar >= 127 and scalar <= 159) or scalar == 1564 or
           scalar == 8206 or scalar == 8207 or (scalar >= 8232 and scalar <= 8238) or
           (scalar >= 8294 and scalar <= 8297) then return false end if
        if not label_space(scalar) then visible = true end if
    end while
    return visible
end fn

fn record_ok(row: permission_record, now: i64) -> bool
    if not permission_id(row.id) or row.issued < 0 or row.issued > now or row.expires <= row.issued then
        return false
    end if
    if row.domain != "agent" and row.domain != "workflow" and row.domain != "data" and
       row.domain != "settings" then return false end if
    if row.state != "pending" and row.state != "granted" then return false end if
    return display_label(row.subject, 256) and display_label(row.purpose, 256) and
        display_label(row.resource, 256) and display_label(row.scope, 256)
end fn

fn detached_row(row: permission_record) -> permission_record
    return permission_record { id: row.id, domain: row.domain, state: row.state,
        subject: row.subject, purpose: row.purpose, resource: row.resource,
        scope: row.scope, issued: row.issued, expires: row.expires }
end fn

fn refused_projection() -> permission_projection
    let empty = permission_stamp { audience_id: "", session_id: "", generation: 0, revision: 0 }
    let inert = permission_view { stamp: empty, last_tick: 0, active: false, rows: [] }
    return permission_projection { status: "refused", view: inert }
end fn

# Capture the complete host revision or return an empty inert view. Check
# uniqueness even for expired rows, so an ID never has two interpretations.
pub fn project_permissions(stamp: permission_stamp, now: i64,
                           records: array<permission_record>) -> permission_projection
    if not permission_id(stamp.audience_id) or not permission_id(stamp.session_id) or
       stamp.generation <= 0 or stamp.revision < 0 or now < 0 or records.len() > 128 then
        return refused_projection()
    end if
    let live: array<permission_record> = []
    let mut index: i64 = 0
    for row in records
        if not record_ok(row, now) then return refused_projection() end if
        let mut prior: i64 = 0
        while prior < index
            if records[prior].id == row.id then return refused_projection() end if
            prior = prior + 1
        end while
        if now < row.expires then live.push(detached_row(row)) end if
        index = index + 1
    end for
    let owner = permission_stamp { audience_id: stamp.audience_id, session_id: stamp.session_id,
        generation: stamp.generation, revision: stamp.revision }
    let view = permission_view { stamp: owner, last_tick: now, active: true, rows: live }
    return permission_projection { status: "ready", view: view }
end fn

pub fn retire_permissions(view: permission_view) -> bool
    let mut held = view
    let was_active = held.active
    held.active = false
    held.rows = []
    return was_active
end fn

fn permission_current(view: permission_view, current: permission_stamp, now: i64) -> bool
    if not view.active then return false end if
    if now < view.last_tick then
        retire_permissions(view)
        return false
    end if
    let mut held = view
    held.last_tick = now
    if current.generation != view.stamp.generation or
       current.revision != view.stamp.revision or current.audience_id != view.stamp.audience_id or
       current.session_id != view.stamp.session_id then return false end if
    return true
end fn

pub fn permission_rows(view: permission_view, current: permission_stamp,
                       now: i64) -> Result<array<permission_record>, text>
    if not permission_current(view, current, now) then return Result.Error("unavailable") end if
    let result: array<permission_record> = []
    for row in view.rows
        if now < row.expires then result.push(detached_row(row)) end if
    end for
    return Result.Ok(result)
end fn

# Recheck the live host stamp and resolve by stable ID, never row position.
# A changed state requires a new ledger revision and another user selection.
pub fn resolve_permission_link(view: permission_view, current: permission_stamp, now: i64,
                               id: text, destination: text) -> Result<permission_link, text>
    if not permission_current(view, current, now) or not permission_id(id) then
        return Result.Error("unavailable")
    end if
    for row in view.rows
        if row.id == id and now < row.expires and
           ((row.state == "pending" and destination == "review") or
            (row.state == "granted" and destination == "revoke")) then
            return Result.Ok(permission_link { id: row.id, destination: destination,
                generation: current.generation, revision: current.revision })
        end if
    end for
    return Result.Error("unavailable")
end fn
