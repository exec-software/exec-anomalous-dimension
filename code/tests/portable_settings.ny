# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.portable_settings

import nil.std.core
import nil.std.system
import anomalous.settings

fn check(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn full_text() -> text
    let mut value = "0123456789abcdef"
    while value.len() < 256
        value = value + value
    end while
    check(value.len() == 256, "incorrect boundary fixture")
    return value
end fn

fn seed(writer: settings_session)
    check(write_setting(writer, "memory", integer_setting(512), 0).version == 1, "first memory value")
    check(write_setting(writer, "label", text_setting("café"), 0).version == 1, "UTF-8 value")
    check(write_setting(writer, "empty", text_setting(""), 0).version == 1, "empty value")
    check(write_setting(writer, "limit", text_setting(full_text()), 0).version == 1, "256-byte value")
    check(write_setting(writer, "limit", text_setting(full_text() + "x"), 1).status == "invalid", "oversize value")
    check(write_setting(writer, "paused", boolean_setting(true), 0).version == 1, "boolean value")
end fn

fn verify(writer: settings_session, version: i64)
    let memory = read_setting(writer, "memory")
    check(memory.status == "ok" and memory.setting.kind == "integer" and memory.version == version and
        memory.setting.quantity == version * 512, "memory or version changed")
    let empty = read_setting(writer, "empty")
    check(empty.status == "ok" and empty.setting.kind == "text" and empty.setting.content == "", "lost empty text")
    check(read_setting(writer, "label").setting.content == "café", "UTF-8 changed")
    check(read_setting(writer, "limit").setting.content == full_text(), "boundary value changed")
    let paused = read_setting(writer, "paused")
    check(paused.setting.kind == "boolean" and paused.setting.enabled, "boolean changed")
end fn

fn main() -> i32
    if arg_count() != 2 then return 2 end if
    let op = arg(0)
    let opened = open_portable_settings(arg(1), op == "create")
    let scope = settings_scope { package_id: "example.host", module_id: "example.host.guest", context_id: "machine" }
    if op == "reject" then
        check(opened.status == "invalid_snapshot", "accepted unsupported snapshot or reported wrong error")
        let denied = bind_settings(opened.store, scope, "preference", "read_write")
        check(write_setting(denied, "memory", integer_setting(512), 0).status == "denied", "usable failed store")
        return 0
    end if
    check(opened.status == "ok", "settings open failed " + opened.status)
    let writer = bind_settings(opened.store, scope, "preference", "read_write")
    let alias = writer
    if op == "create" then seed(writer) end if
    if op == "update" then
        verify(writer, 1)
        check(write_setting(writer, "memory", integer_setting(1024), 1).version == 2, "memory update")
        check(write_setting(writer, "memory", integer_setting(2048), 1).status == "conflict", "accepted stale write")
        verify(writer, 2)
    else if op == "updated" then verify(writer, 2)
    else if op == "create" or op == "initial" then verify(writer, 1)
    else return 2
    end if
    close_settings(writer)
    check(read_setting(alias, "memory").status == "denied", "closed session alias retained access")
    let fresh = bind_setting(opened.store, scope, "preference", "memory", "read")
    check(settings_current(fresh) and not settings_current(alias), "reused binding revived an alias")
    check(close_settings_store(opened.store).unwrap(), "release lock")
    check(read_setting(fresh, "memory").status == "denied", "closed store retained access")
    return 0
end fn
