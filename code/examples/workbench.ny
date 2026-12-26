# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.workbench

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.system
import anomalous.application
import anomalous.desk
import anomalous.settings

# A trusted sample shell knows its profiles and its installed Studio package.
# The package cannot choose its host's settings scope or publish a personal view.
fn choose_view(store: settings_store, app: Value, profile: text, requested: text) -> Result<desk_tab, text>
    let scope = settings_scope {
        package_id: "example.shell", module_id: "example.shell.reactor", context_id: profile
    }
    let access = if requested == "" then "read" else "read_write" end if
    let package_id = text_value(object_get(app, "id").unwrap().unwrap()).unwrap()
    let session = bind_setting(store, scope, "personal", package_id, access)
    let previous = read_setting(session, package_id)
    if previous.status != "ok" and previous.status != "missing" then
        return Result.Error(previous.status)
    end if
    if previous.status == "ok" and previous.setting.kind != "text" then
        return Result.Error("Unexpected preference type")
    end if

    # A missing preference selects the package default. Validate a remembered
    # ID against the current declaration before creating a new live tab.
    let id = if requested == "" then previous.setting.content else requested end if
    let chosen = select_view(app, id)
    if chosen.is_error() then return Result.Error("Unknown view") end if
    let view = chosen.unwrap()
    let tab = desk_tab {
        id: "live-1", title: text_value(object_get(view, "title").unwrap().unwrap()).unwrap(),
        package_id: package_id, application: text_value(object_get(app, "title").unwrap().unwrap()).unwrap(),
        view_id: text_value(object_get(view, "id").unwrap().unwrap()).unwrap(),
        action_id: "", action_title: "", personal: false
    }
    let strip = add_desk(empty_strip(), tab)
    if strip.is_error() then return Result.Error(strip.unwrap_error()) end if
    if requested != "" and requested != previous.setting.content then
        let saved = write_setting(session, package_id, text_setting(tab.view_id), previous.version)
        if saved.status != "ok" then return Result.Error(saved.status) end if
    end if
    return active_desk(strip.unwrap())
end fn

fn main() -> i32
    if arg_count() < 3 or arg_count() > 4 then return 2 end if
    let action = arg(0)
    let profile = arg(2)
    if profile != "default" and profile != "a2e" and profile != "named.review" then return 2 end if
    let mut requested = ""
    if action == "select" then
        if arg_count() != 4 then return 2 end if
        requested = arg(3)
        if requested == "" then return 2 end if
    else
        if (action != "create" and action != "show") or arg_count() != 3 then return 2 end if
    end if
    let app = open_application(read_text("code/examples/studio.nildata").unwrap()).unwrap()
    let opened = open_persistent_settings(arg(1), action == "create")
    if opened.status != "ok" then
        write_error(opened.status + "\n")
        return 1
    end if
    let result = choose_view(opened.store, app, profile, requested)
    # Closing the host invalidates all its sessions, including error paths.
    if close_settings_store(opened.store).is_error() then return 1 end if
    if result.is_error() then
        write_error(result.unwrap_error() + "\n")
        return 1
    end if
    let current = result.unwrap()
    println(profile + "  " + current.package_id + "  " + current.view_id)
    return 0
end fn
