# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.properties
import nil.std.core
import nil.std.io
import nil.std.text
import anomalous.properties
import anomalous.settings
import anomalous.admission
import anomalous.warrant

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn caller(id: text, actor: i64, context: text) -> admission_subject
    return admission_subject {
        principal_id: id, session_id: id + "-session", actor: actor,
        context_id: context, instance_id: "editor-1", target_id: "note-1", target_generation: 1
    }
end fn

fn theme(access: text) -> property_rule
    return property_rule {
        package_id: "example.studio", package_version: "1.0.0", module_id: "example.studio.editor",
        property_name: "theme", value_type: "string", label: "preference", access: access
    }
end fn

fn empty_result(reply: setting_result, expected: text)
    require(reply.status == expected, "expected " + expected + ", got " + reply.status)
    require(reply.version == 0 and reply.label == "" and reply.setting.kind == "", "disclosed metadata")
    require(reply.setting.content == "" and reply.setting.quantity == 0 and not reply.setting.enabled,
            "disclosed property value")
end fn

fn denied(reply: setting_result)
    empty_result(reply, "denied")
end fn

fn check_sharing(source: text)
    let store = new_settings_store()
    let person = caller("author", actor_person, "notes")
    let agent = caller("assistant", actor_agent, "notes")
    let other = caller("assistant", actor_agent, "review")
    let owner = start_admission_session(person, "resource-1", "audit-1")
    let assistant = start_admission_session(agent, "resource-1", "audit-2")
    let review = start_admission_session(other, "resource-1", "audit-3")
    let writer = open_property(store, owner, source, theme("read_write"), 10, 20)
    let mut rule = theme("read")
    let reader = open_property(store, assistant, source, rule, 10, 20)
    rule.access = "read_write"
    let separate = open_property(store, review, source, theme("read"), 10, 20)

    # Type checking must work before a stored value can establish its type.
    let wrong = write_property(writer, "resource-1", source, person, 10, integer_setting(1), 0)
    empty_result(wrong, "type_mismatch")
    require(read_property(reader, "resource-1", source, agent, 10).status == "missing", "implicit create")
    let saved = write_property(writer, "resource-1", source, person, 11, text_setting("dark"), 0)
    require(saved.status == "ok" and saved.version == 1, "initial write")
    let shared = read_property(reader, "resource-1", source, agent, 11)
    require(shared.status == "ok" and shared.setting.content == "dark" and shared.version == 1, "shared read")
    require(read_property(separate, "resource-1", source, other, 11).status == "missing", "cross-context read")
    denied(write_property(reader, "resource-1", source, agent, 12, text_setting("light"), 1))
    let stale = write_property(writer, "resource-1", source, person, 12, text_setting("light"), 0)
    require(stale.status == "conflict", "lost version check")
    require(read_property(writer, "resource-1", source, person, 12).setting.content == "dark", "failed write persisted")
    let alias = writer
    require(close_property(alias) and not close_property(writer), "close through alias")
    denied(write_property(writer, "resource-1", source, person, 13, text_setting("light"), 1))
    let next = open_property(store, owner, source, theme("read_write"), 13, 20)
    require(write_property(next, "resource-1", source, person, 13, text_setting("light"), 1).version == 2,
            "reopening lost the property or revoked the parent")
    denied(read_property(alias, "resource-1", source, person, 14))
    require(revoke_admission_session(owner), "parent revocation")
    denied(read_property(next, "resource-1", source, person, 14))
    denied(write_property(next, "resource-1", source, person, 14, text_setting("dark"), 2))
    denied(read_property(open_property(store, owner, source, theme("read"), 14, 20),
                         "resource-1", source, person, 14))
end fn

fn check_declared_types(source: text)
    let store = new_settings_store()
    let person = caller("author", actor_person, "notes")
    let owner = start_admission_session(person, "resource-1", "audit-6")
    let numeric = replace_first(source, "type is \"string\"", "type is \"number\"")
    let mut rule = theme("read_write")
    rule.value_type = "number"
    let number = open_property(store, owner, numeric, rule, 10, 20)
    let count = integer_setting(-4294967297)
    require(write_property(number, "resource-1", numeric, person, 10, count, 0).status == "ok", "signed write")
    let previous = read_property(number, "resource-1", numeric, person, 11)
    require(previous.status == "ok" and previous.setting.kind == "integer" and
            previous.setting.quantity == -4294967297, "signed 64-bit round trip")
    require(close_property(number), "close number")

    # A new declaration reusing a key must not relabel an old value.
    let logical = replace_first(source, "type is \"string\"", "type is \"boolean\"")
    rule.value_type = "boolean"
    let changed = open_property(store, owner, logical, rule, 12, 20)
    empty_result(read_property(changed, "resource-1", logical, person, 12), "type_mismatch")
    empty_result(write_property(changed, "resource-1", logical, person, 13, boolean_setting(true), 1),
                 "type_mismatch")

    let reviewer = caller("author", actor_person, "review")
    let review = start_admission_session(reviewer, "resource-1", "audit-7")
    let flag = open_property(store, review, logical, rule, 14, 20)
    let saved = write_property(flag, "resource-1", logical, reviewer, 14, boolean_setting(true), 0)
    require(saved.status == "ok" and saved.version == 1, "boolean write")
    let current = read_property(flag, "resource-1", logical, reviewer, 15)
    require(current.status == "ok" and current.setting.kind == "boolean" and current.setting.enabled,
            "boolean round trip")
end fn

fn check_retirement(source: text)
    let store = new_settings_store()
    let person = caller("author", actor_person, "notes")
    let host = start_admission_session(person, "resource-1", "audit-4")
    let rule = theme("read_write")
    let wrong = open_property(store, host, source, rule, 10, 20)
    let mut changed = caller("author", actor_person, "notes")
    changed.session_id = "new-login"
    denied(write_property(wrong, "resource-1", source, changed, 11, text_setting("dark"), 0))
    denied(read_property(wrong, "resource-1", source, person, 12))

    let replaced = open_property(store, host, source, rule, 12, 20)
    let revision = replace_first(source, "Preferred writing theme.", "Writing theme.")
    denied(read_property(replaced, "resource-1", revision, person, 13))
    denied(read_property(replaced, "resource-1", source, person, 13))

    let clock = open_property(store, host, source, rule, 13, 20)
    require(read_property(clock, "resource-1", source, person, 15).status == "missing", "live clock")
    denied(read_property(clock, "resource-1", source, person, 14))
    denied(read_property(clock, "resource-1", source, person, 16))
    let expired = open_property(store, host, source, rule, 16, 18)
    denied(write_property(expired, "resource-1", source, person, 18, text_setting("dark"), 0))
    denied(read_property(expired, "resource-1", source, person, 17))

    let first = open_property(store, host, source, rule, 18, 25)
    let sibling = open_property(store, host, source, rule, 18, 25)
    require(read_property(sibling, "resource-1", source, person, 18).status == "missing", "live sibling")
    denied(read_property(first, "resource-2", source, person, 19))
    denied(read_property(sibling, "resource-1", source, person, 19))
    require(not revoke_admission_session(host), "changed generation left parent live")
end fn

fn invalid(store: settings_store, host: admission_session, source: text, rule: property_rule)
    let binding = open_property(store, host, source, rule, 10, 20)
    let person = caller("author", actor_person, "notes")
    denied(read_property(binding, "resource-1", source, person, 10))
    denied(write_property(binding, "resource-1", source, person, 10, text_setting("light"), 0))
    require(not close_property(binding), "opened invalid property")
end fn

fn check_rules(source: text)
    let store = new_settings_store()
    let person = caller("author", actor_person, "notes")
    let host = start_admission_session(person, "resource-1", "audit-5")
    invalid(store, host, "broken", theme("read_write"))
    invalid(store, host, source, theme("admin"))
    let mut rule = theme("read")
    rule.package_id = "example.other"
    invalid(store, host, source, rule)
    rule = theme("read")
    rule.package_version = "2.0.0"
    invalid(store, host, source, rule)
    rule = theme("read")
    rule.module_id = "example.studio.preview"
    invalid(store, host, source, rule)
    rule = theme("read")
    rule.property_name = "font"
    invalid(store, host, source, rule)
    rule = theme("read")
    rule.value_type = "number"
    invalid(store, host, source, rule)
    rule = theme("read")
    rule.label = ""
    invalid(store, host, source, rule)
    let expired = open_property(store, host, source, theme("read"), 10, 10)
    require(not close_property(expired), "opened empty lifetime")
    let valid = open_property(store, host, source, theme("read"), 10, 20)
    require(close_property(valid), "invalid opens disabled a valid session")
end fn

fn main() -> i32
    let source = read_text("code/examples/studio.nildata").unwrap()
    check_sharing(source)
    check_declared_types(source)
    check_retirement(source)
    check_rules(source)
    println("Hosted property checks passed")
    return 0
end fn
