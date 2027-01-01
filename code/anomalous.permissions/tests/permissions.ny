# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.permissions

import nil.std.core
import nil.std.text
import nil.std.system
import anomalous.permissions

fn check(ok: bool, label: text)
    if not ok then panic("Permission hub check failed for " + label) end if
end fn

fn owner() -> permission_stamp
    return permission_stamp { audience_id: "owner", session_id: "desk-1", generation: 3, revision: 6 }
end fn

fn entry(id: text, domain: text, state: text, issued: i64, expires: i64) -> permission_record
    return permission_record {
        id: id, domain: domain, state: state, subject: "Studio", purpose: "Preview the selected note",
        resource: "Café notes", scope: "This session", issued: issued, expires: expires
    }
end fn

fn pending() -> permission_record
    return entry("notes.read", "data", "pending", 10, 20)
end fn

fn rejected(projection: permission_projection, label: text)
    check(projection.status == "refused", label)
    check(permission_rows(projection.view, owner(), 11).is_error(), "partial rows after " + label)
    check(resolve_permission_link(projection.view, owner(), 11, "notes.read", "review").is_error(),
          "partial link after " + label)
    check(not retire_permissions(projection.view), "active rejection after " + label)
end fn

fn bad_record(record: permission_record, label: text)
    rejected(project_permissions(owner(), 10, [pending(), record]), label)
end fn

fn check_validation()
    let none: array<permission_record> = []
    let mut first = owner()
    first.revision = 0
    let empty = project_permissions(first, 0, none)
    check(empty.status == "ready" and permission_rows(empty.view, first, 0).unwrap().len() == 0,
          "empty initial revision")
    rejected(project_permissions(owner(), -1, none), "negative time")
    let mut stamp = owner()
    stamp.audience_id = "-owner"
    rejected(project_permissions(stamp, 10, [pending()]), "invalid audience")
    stamp = owner()
    stamp.session_id = ""
    rejected(project_permissions(stamp, 10, [pending()]), "empty session")
    stamp = owner()
    stamp.generation = 0
    rejected(project_permissions(stamp, 10, [pending()]), "missing generation")
    stamp = owner()
    stamp.revision = -1
    rejected(project_permissions(stamp, 10, [pending()]), "negative revision")

    bad_record(pending(), "duplicate")
    bad_record(entry("notes.read", "settings", "granted", 0, 10), "duplicate expired ID")
    bad_record(entry("other", "system", "granted", 1, 20), "unknown domain")
    bad_record(entry("other", "agent", "approved", 1, 20), "unknown state")
    bad_record(entry("other", "workflow", "pending", -1, 20), "negative issuance")
    bad_record(entry("other", "data", "pending", 11, 20), "future issuance")
    bad_record(entry("other", "settings", "pending", 10, 10), "zero lifetime")
    bad_record(entry("other", "settings", "pending", 9, 8), "reversed lifetime")
    for id in ["", ".id", "_id", "-id", ":id", "bad id", "café", "a/b", "a\n", repeat("a", 129)]
        bad_record(entry(id, "data", "pending", 0, 20), "invalid ID")
    end for

    let mut sample = entry(repeat("a", 128), "agent", "granted", 0, 20)
    sample.resource = repeat("é", 128)
    let limit = project_permissions(owner(), 10, [sample])
    check(limit.status == "ready", "valid 128-byte ID and 256-byte display field")
    sample.resource = sample.resource + "x"
    bad_record(sample, "overlong display field in bytes")
    sample = entry("1.a_b-c:d", "agent", "granted", 0, 20)
    sample.purpose = "Inspect 文字 and 🎨"
    check(project_permissions(owner(), 10, [sample]).status == "ready", "ID punctuation and UTF-8")
    let nbsp = from_byte(194) + from_byte(160)
    let ideographic = from_byte(227) + from_byte(128) + from_byte(128)
    for space in ["   ", nbsp, ideographic, " " + nbsp + ideographic + " "]
        sample.subject = space
        bad_record(sample, "blank subject")
    end for
    sample.subject = nbsp + "Studio" + ideographic
    check(project_permissions(owner(), 10, [sample]).status == "ready", "visible text among Unicode spaces")
    sample.subject = "Studio"
    sample.purpose = ""
    bad_record(sample, "empty purpose")
    sample.purpose = "Save"
    sample.scope = "today\nonly"
    bad_record(sample, "multiline scope")
    sample.scope = "This session"
    for value in ["a\tb", "x" + from_byte(31), "x" + from_byte(127), from_byte(194) + from_byte(133),
                  from_byte(128), from_byte(195), from_byte(192) + from_byte(175),
                  from_byte(237) + from_byte(160) + from_byte(128),
                  from_byte(244) + from_byte(144) + from_byte(128) + from_byte(128)]
        sample.resource = value
        bad_record(sample, "control or malformed UTF-8")
    end for
    # Unicode directional override U+202E, isolate U+2066 and Arabic letter mark.
    for mark in [from_byte(226) + from_byte(128) + from_byte(174),
                 from_byte(226) + from_byte(129) + from_byte(166), from_byte(216) + from_byte(156)]
        sample.resource = "Read " + mark + "only"
        bad_record(sample, "directional control")
    end for
    # The legacy native text ABI cannot construct NUL. Exercise this
    # additional rejection in the strict interpreter with the nul argument.
    if arg_count() == 1 and arg(0) == "nul" then
        sample.resource = "a" + from_byte(0) + "b"
        check(sample.resource.len() == 3, "NUL fixture preserved")
        bad_record(sample, "embedded NUL")
        println("Permission NUL checks passed")
    end if
    sample.resource = ""
    sample.expires = 10
    bad_record(sample, "malformed expired record")
end fn

fn check_count()
    let mut records: array<permission_record> = []
    let mut index: i64 = 0
    while index < 128
        records.push(entry("r" + Convert.i64_to_text(index), "workflow", "granted", 0, 30))
        index = index + 1
    end while
    let full = project_permissions(owner(), 10, records)
    check(full.status == "ready" and permission_rows(full.view, owner(), 10).unwrap().len() == 128,
          "full review")
    records.push(entry("old", "agent", "granted", 0, 10))
    rejected(project_permissions(owner(), 10, records), "count before filtering expired records")
end fn

fn check_detachment()
    let mut stamp = owner()
    let mut records = [pending()]
    let projection = project_permissions(stamp, 10, records)
    check(projection.status == "ready", "projection")
    stamp.session_id = "other"
    records[0].state = "granted"
    records[0].subject = "Edited"
    records.push(entry("later", "agent", "pending", 10, 30))
    let view = projection.view
    let rows = permission_rows(view, owner(), 10).unwrap()
    check(rows.len() == 1 and rows[0].subject == "Studio" and rows[0].state == "pending", "input alias")
    rows[0].id = "replaced"
    rows[0].state = "granted"
    rows[0].resource = "Other"
    rows[0].expires = 11
    let next = permission_rows(view, owner(), 11).unwrap()
    check(next.len() == 1 and next[0].id == "notes.read" and next[0].domain == "data" and
          next[0].state == "pending" and next[0].resource == "Café notes" and next[0].issued == 10 and
          next[0].expires == 20 and next[0].purpose == "Preview the selected note" and
          next[0].scope == "This session", "output alias")
    let action = resolve_permission_link(view, owner(), 11, "notes.read", "review").unwrap()
    check(action.id == "notes.read" and action.destination == "review" and action.generation == 3 and
          action.revision == 6, "review link")
    check(retire_permissions(view) and not retire_permissions(projection.view), "shared retirement")
    check(permission_rows(projection.view, owner(), 12).is_error() and
          resolve_permission_link(projection.view, owner(), 12, "notes.read", "review").is_error(),
          "retired alias")
end fn

fn mismatch(view: permission_view, wrong: permission_stamp)
    check(permission_rows(view, wrong, 11).is_error(), "stale rows")
    check(resolve_permission_link(view, wrong, 11, "notes.read", "review").is_error(), "stale review")
    check(permission_rows(view, owner(), 11).unwrap().len() == 1, "mismatch replaced current view")
end fn

fn check_identity()
    let view = project_permissions(owner(), 10, [pending()]).view
    let mut other = owner()
    other.audience_id = "different"
    mismatch(view, other)
    other = owner()
    other.session_id = "desk-2"
    mismatch(view, other)
    other = owner()
    other.generation = 4
    mismatch(view, other)
    other = owner()
    other.revision = 5
    mismatch(view, other)
    check(resolve_permission_link(view, owner(), 11, "notes.read", "review").unwrap().revision == 6,
          "current revision after mismatch")
end fn

fn check_time_and_links()
    let old = entry("past", "workflow", "pending", 1, 10)
    let granted = entry("agent:1", "agent", "granted", 0, 30)
    let view = project_permissions(owner(), 10, [old, pending(), granted]).view
    let visible = permission_rows(view, owner(), 10).unwrap()
    check(visible.len() == 2 and visible[0].id == "notes.read" and visible[1].id == "agent:1",
          "initial expiry and display order")
    check(resolve_permission_link(view, owner(), 10, "past", "review").is_error(), "old request")
    check(resolve_permission_link(view, owner(), 10, "unknown", "review").is_error(), "missing record")
    check(resolve_permission_link(view, owner(), 10, "notes.read", "revoke").is_error(), "revoke pending")
    check(resolve_permission_link(view, owner(), 10, "agent:1", "review").is_error(), "review granted")
    check(resolve_permission_link(view, owner(), 10, "notes.read", "approve").is_error(), "unknown route")
    check(resolve_permission_link(view, owner(), 19, "notes.read", "review").unwrap().id == "notes.read",
          "before expiry")
    check(resolve_permission_link(view, owner(), 20, "notes.read", "review").is_error(), "exact expiry")
    let remaining = permission_rows(view, owner(), 20).unwrap()
    check(remaining.len() == 1 and remaining[0].id == "agent:1", "filter on read")
    let action = resolve_permission_link(view, owner(), 29, "agent:1", "revoke").unwrap()
    check(action.id == "agent:1" and action.destination == "revoke", "revocation link")
    check(permission_rows(view, owner(), 29).unwrap()[0].state == "granted", "navigation revoked a grant")
    check(permission_rows(view, owner(), 30).unwrap().len() == 0, "navigation did not change expiry")
    check(resolve_permission_link(view, owner(), 30, "agent:1", "revoke").is_error(), "expired grant")
    check(permission_rows(view, owner(), 19).is_error() and permission_rows(view, owner(), 31).is_error(),
          "clock reversal retired all rows")

    let second = project_permissions(owner(), 10, [pending()]).view
    check(permission_rows(second, owner(), 15).unwrap().len() == 1, "advance clock")
    check(resolve_permission_link(second, owner(), 14, "notes.read", "review").is_error() and
          permission_rows(second, owner(), 16).is_error(), "link reversal retired view")
    let third = project_permissions(owner(), 10, [pending()]).view
    check(permission_rows(third, owner(), 9).is_error() and permission_rows(third, owner(), 10).is_error(),
          "clock before projection")

    let fourth = project_permissions(owner(), 10, [pending()]).view
    let alias = fourth
    let mut stale = owner()
    stale.session_id = "desk-2"
    check(permission_rows(fourth, owner(), 15).unwrap().len() == 1, "advance before mismatch")
    check(permission_rows(fourth, stale, 14).is_error(), "wrong caller and reversed clock")
    check(permission_rows(alias, owner(), 16).is_error(), "mismatch hid reversal from alias")
end fn

fn main() -> i64
    check_validation()
    check_count()
    check_detachment()
    check_identity()
    check_time_and_links()
    println("Permission hub checks passed")
    return 0
end fn
