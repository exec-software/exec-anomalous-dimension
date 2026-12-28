# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.persistence

import nil.std.core
import nil.std.io
import nil.std.system
import anomalous.settings

fn check(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn scope(context: text) -> settings_scope
    return settings_scope { package_id: "example.studio", module_id: "example.studio.editor", context_id: context }
end fn

fn denied(store: settings_store)
    let writer = bind_settings(store, scope("work"), "private", "read_write")
    check(write_setting(writer, "theme", text_setting("new"), 0).status == "denied", "usable failed store")
end fn

fn create_store(directory: text)
    let created = open_persistent_settings(directory, true)
    check(created.status == "ok", "could not create settings: " + created.status)
    let store = created.store
    let blocked = open_persistent_settings(directory, false)
    check(blocked.status == "lock_unavailable", "shared exclusive lock")
    denied(blocked.store)
    let editor = bind_settings(store, scope("work"), "private", "read_write")
    let second = bind_settings(store, scope("home"), "preference", "read_write")
    check(write_setting(editor, "theme", text_setting("dark"), 0).version == 1, "first commit")
    check(write_setting(editor, "theme", text_setting("blue"), 1).version == 2, "update")
    check(write_setting(editor, "zoom", integer_setting(-9), 0).status == "ok", "signed integer")
    check(write_setting(editor, "title", text_setting("café\nA\0B"), 0).status == "ok", "text")
    check(write_setting(second, "theme", boolean_setting(true), 0).status == "ok", "other context")
    check(close_settings_store(store).unwrap(), "close")
    check(close_settings_store(store).unwrap(), "double close")
    denied(store)
    let existing = open_persistent_settings(directory, true)
    check(existing.status == "already_exists", "clobbered existing store")
    denied(existing.store)
    let reopened = open_persistent_settings(directory, false)
    check(reopened.status == "ok", "failed open leaked lock")
    check(read_setting(editor, "theme").status == "denied", "old session revived")
    check(close_settings_store(reopened.store).unwrap(), "release after reopen")
end fn

fn verify_store(store: settings_store)
    let reader = bind_settings(store, scope("work"), "private", "read")
    let editor = bind_settings(store, scope("work"), "private", "read_write")
    let other = bind_settings(store, scope("home"), "preference", "read")
    let wrong = bind_settings(store, scope("work"), "preference", "read_write")
    let only = bind_setting(store, scope("work"), "private", "theme", "read_write")
    check(settings_current(only) and read_setting(only, "theme").version == 2, "narrow reopen")
    let hidden = read_setting(only, "title")
    check(hidden.status == "denied" and hidden.setting.kind == "" and hidden.version == 0, "sibling read")
    check(write_setting(only, "zoom", integer_setting(9), 1).status == "denied", "sibling update")
    check(write_setting(only, "new", boolean_setting(true), 0).status == "denied", "sibling create")
    close_settings(only)
    check(not settings_current(only), "freshness on closed binding")
    let theme = read_setting(reader, "theme")
    check(theme.status == "ok" and theme.version == 2 and theme.setting.content == "blue", "lost update")
    check(theme.label == "private" and theme.setting.kind == "text", "lost metadata")
    check(read_setting(reader, "zoom").setting.quantity == -9, "lost integer")
    check(read_setting(reader, "title").setting.content == "café\nA\0B", "text changed")
    check(read_setting(other, "theme").setting.enabled, "wrong context")
    check(read_setting(wrong, "theme").status == "denied", "wrong label")
    check(write_setting(reader, "theme", text_setting("bad"), 2).status == "denied", "read-only")
    check(write_setting(editor, "theme", text_setting("bad"), 1).status == "conflict", "stale version")
    check(write_setting(editor, "theme", integer_setting(0), 2).status == "type_mismatch", "type changed")
end fn

fn main() -> i32
    if arg_count() != 2 then return 2 end if
    let action = arg(0)
    let directory = arg(1)
    # Only the interpreter can construct a text value containing NUL.
    if action == "portable-write" then
        let opened = open_portable_settings(directory, true)
        check(opened.status == "ok", "portable create")
        let writer = bind_setting(opened.store, scope("work"), "private", "title", "read_write")
        check(write_setting(writer, "title", text_setting("original"), 0).status == "ok", "portable text")
        let path = directory + "/settings.bin"
        let saved = sha256_hex(read_regular_bytes(path, 262144).unwrap()).unwrap()
        check(write_setting(writer, "title", text_setting("A\0B"), 1).status == "invalid", "accepted NUL")
        let retained = read_setting(writer, "title")
        check(retained.version == 1 and retained.setting.content == "original", "changed after invalid write")
        check(sha256_hex(read_regular_bytes(path, 262144).unwrap()).unwrap() == saved, "changed portable snapshot")
        check(close_settings_store(opened.store).unwrap(), "close portable")
        return 0
    end if
    if action == "create" then
        create_store(directory)
        return 0
    end if
    let opened = open_persistent_settings(directory, false)
    if action == "reject" then
        check(opened.status != "ok", "opened invalid store")
        denied(opened.store)
        return 0
    end if
    check(opened.status == "ok", "could not recover: " + opened.status)
    let store = opened.store
    verify_store(store)
    if action == "changed" or action == "stale-read" or action == "preflight" then
        let writer = bind_settings(store, scope("work"), "private", "read_write")
        let path = directory + "/settings.bin"
        check(write_text(path, "unexpected").unwrap(), "fixture change failed")
        if action == "preflight" then
            check(not settings_current(writer), "preflight accepted changed bytes")
        else
            let result = if action == "stale-read" then read_setting(writer, "theme")
                         else write_setting(writer, "theme", text_setting("bad"), 2) end if
            check(result.status == "storage_changed" and result.version == 0 and
                  result.setting.kind == "" and result.label == "", "stale data exposed")
        end if
        check(not settings_current(writer), "invalidated store still current")
        check(read_setting(writer, "theme").status == "denied", "continued from stale state")
        check(read_text(path).unwrap() == "unexpected", "overwrote unexpected state")
    else
        if action != "verify" then return 2 end if
    end if
    check(close_settings_store(store).unwrap(), "release after recovery")
    return 0
end fn
