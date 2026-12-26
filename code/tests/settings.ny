# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.settings
import anomalous.settings

fn check(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn scope_for(package_id: text, module_id: text, context_id: text) -> settings_scope
    return settings_scope { package_id: package_id, module_id: module_id, context_id: context_id }
end fn

fn expect_denied(result: setting_result)
    check(result.status == "denied", "expected denial")
    check(result.version == 0 and result.label == "" and result.setting.kind == "", "disclosed metadata")
    check(result.setting.content == "" and result.setting.quantity == 0 and not result.setting.enabled, "disclosed data")
end fn

fn exercise_access(store: settings_store, scope: settings_scope)
    let writer = bind_settings(store, scope, "preference", "read_write")
    let reader = bind_settings(store, scope, "preference", "read")
    let other = bind_settings(store, scope, "other", "read_write")
    let denied = bind_settings(store, scope, "preference", "admin")
    let dark = text_setting("dark")
    expect_denied(write_setting(denied, "theme", dark, 0))
    expect_denied(write_setting(reader, "theme", dark, 0))
    check(read_setting(reader, "theme").status == "missing", "implicit create")
    check(write_setting(writer, "theme", dark, 1).status == "conflict", "update absent")

    let mut incoming = text_setting("dark")
    let created = write_setting(writer, "theme", incoming, 0)
    check(created.status == "ok" and created.version == 1, "create")
    check(created.label == "preference" and created.setting.kind == "text", "typed label")
    incoming.content = "edited by caller"
    let mut outgoing = created.setting
    outgoing.content = "edited reply"
    let before = read_setting(reader, "theme")
    check(before.setting.content == "dark", "shared read")
    expect_denied(read_setting(other, "theme"))
    expect_denied(write_setting(other, "theme", text_setting("public"), 1))
    expect_denied(write_setting(reader, "theme", dark, 1))
    check(write_setting(writer, "theme", dark, 0).status == "conflict", "duplicate create")
    check(write_setting(writer, "theme", integer_setting(1), 1).status == "type_mismatch", "changed type")

    let saved = write_setting(writer, "theme", text_setting("light"), before.version)
    check(saved.status == "ok" and saved.version == 2, "version increment")
    check(write_setting(writer, "theme", dark, before.version).status == "conflict", "stale save")
    check(before.setting.content == "dark", "changed earlier snapshot")
    let current = read_setting(reader, "theme")
    check(current.version == 2 and current.setting.content == "light", "conflict mutated state")

    let alias = writer
    close_settings(writer)
    expect_denied(read_setting(alias, "theme"))
    let replacement = bind_settings(store, scope, "preference", "read_write")
    close_settings(alias)
    expect_denied(write_setting(writer, "theme", dark, 2))
    check(write_setting(replacement, "theme", dark, 2).version == 3, "stale close affected replacement")
    check(read_setting(reader, "theme").version == 3, "unrelated binding revoked")
    close_settings(replacement)
    close_settings(reader)
    close_settings(other)
end fn

fn exercise_scope(store: settings_store)
    for scope in [scope_for("org.different", "editor", "work"),
                  scope_for("org.example", "view", "work"),
                  scope_for("org.example", "editor", "home")]
        let isolated = bind_settings(store, scope, "preference", "read_write")
        check(read_setting(isolated, "theme").status == "missing", "cross-scope read")
        check(write_setting(isolated, "theme", boolean_setting(true), 0).status == "ok", "independent key")
        check(read_setting(isolated, "theme").setting.enabled, "boolean read")
        close_settings(isolated)
    end for
    let mut requested = scope_for("org.example", "editor", "work")
    let bound = bind_settings(store, requested, "preference", "read")
    requested.context_id = "home"
    check(read_setting(bound, "theme").version == 3, "caller changed an existing binding")
    close_settings(bound)
    let bad = bind_settings(store, scope_for("org.example", "editor", "../work"), "preference", "read")
    expect_denied(read_setting(bad, "theme"))
    expect_denied(read_setting(bind_settings(store, requested, "", "read"), "theme"))
end fn

fn exercise_property(scope: settings_scope)
    let store = new_settings_store()
    let owner = bind_settings(store, scope, "private", "read_write")
    check(write_setting(owner, "secret", text_setting("private"), 0).version == 1, "sibling")
    let theme = bind_setting(store, scope, "private", "theme", "read_write")
    check(settings_current(theme), "new binding")
    for key in ["secret", "missing", "Theme", "theme.dark", "", "*"]
        expect_denied(read_setting(theme, key))
        expect_denied(write_setting(theme, key, text_setting("other"), 0))
    end for
    expect_denied(write_setting(theme, "secret", text_setting("other"), 1))
    check(read_setting(owner, "secret").setting.content == "private", "sibling changed")
    check(read_setting(owner, "missing").status == "missing", "created sibling")
    check(write_setting(theme, "theme", text_setting("dark"), 0).version == 1, "exact create")
    let reader = bind_setting(store, scope, "private", "theme", "read")
    check(read_setting(reader, "theme").setting.content == "dark", "narrow read")
    expect_denied(write_setting(reader, "theme", text_setting("light"), 1))
    close_settings(theme)
    let sibling = bind_setting(store, scope, "private", "secret", "read")
    check(not settings_current(theme) and settings_current(sibling), "stale slot revived")
    expect_denied(read_setting(theme, "secret"))
    expect_denied(read_setting(sibling, "theme"))
    for key in ["", "a..b", ".", "*", "theme/child"]
        let bad = bind_setting(store, scope, "private", key, "read_write")
        check(not settings_current(bad), "invalid property became wildcard")
        expect_denied(read_setting(bad, "secret"))
        expect_denied(write_setting(bad, "theme", text_setting("bad"), 1))
    end for
end fn

fn exercise_limits(scope: settings_scope)
    let store = new_settings_store()
    let writer = bind_settings(store, scope, "preference", "read_write")
    let setting = integer_setting(-9)
    for name in ["", ".", "..", "x..y", "a/b", "name*", "name\n", "two words", "x\0y", "café"]
        check(write_setting(writer, name, setting, 0).status == "invalid", "invalid name")
    end for
    let invalid = setting_value { kind: "integer", quantity: 9, content: "hidden", enabled: false }
    check(write_setting(writer, "count", invalid, 0).status == "invalid", "inactive payload")
    check(write_setting(writer, "count", setting, -1).status == "invalid", "negative version")
    let mut name = ""
    let mut i: i32 = 0
    while i < 64
        name = name + "x"
        check(write_setting(writer, name, setting, 0).status == "ok", "row capacity")
        i = i + 1
    end while
    check(read_setting(writer, name).setting.quantity == -9, "integer read")
    check(write_setting(writer, name + "x", setting, 0).status == "invalid", "name bound")
    check(write_setting(writer, "overflow", setting, 0).status == "full", "row overflow")
    check(write_setting(writer, name, setting, 1).version == 2, "update at capacity")

    let block = name + name + name + name
    let fresh = new_settings_store()
    let client = bind_settings(fresh, scope, "preference", "read_write")
    check(write_setting(client, "title", text_setting(block), 0).status == "ok", "text bound")
    check(write_setting(client, "title", text_setting(block + "x"), 1).status == "invalid", "oversized text")
    check(write_setting(client, "title", text_setting(block.substr(0, 255) + "é"), 1).status == "invalid", "byte limit")
    i = 1
    while i < 16
        let reader = bind_settings(fresh, scope, "preference", "read")
        check(read_setting(reader, "title").version == 1, "session capacity")
        i = i + 1
    end while
    let overflow = bind_settings(fresh, scope, "preference", "read")
    expect_denied(read_setting(overflow, "title"))
    close_settings(client)
    let reopened = bind_settings(fresh, scope, "preference", "read")
    check(read_setting(reopened, "title").setting.content == block, "reuse at capacity")
    expect_denied(read_setting(client, "title"))
end fn

fn main() -> i32
    let store = new_settings_store()
    let scope = scope_for("org.example", "editor", "work")
    exercise_access(store, scope)
    exercise_scope(store)
    exercise_property(scope)
    exercise_limits(scope)
    println("settings checks passed")
    return 0
end fn
