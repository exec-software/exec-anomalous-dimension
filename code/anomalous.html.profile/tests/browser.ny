# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.html_profile_browser

import nil.std.core
import nil.std.io
import nil.std.system.std_sys
import nil.std.threading
import nil.std.ui
import nilwebview
import anomalous.html
import anomalous.html.profile

fn check(ok: bool, label: text)
    if not ok then panic("Profile check failed: " + label) end if
end fn

fn next_event(view: html_control) -> nilwebview::Event
    let mut tries: i64 = 0
    while tries < 6000
        let polled = poll_html(view)
        if polled.is_error() then panic(polled.unwrap_error()) end if
        let item = polled.unwrap()
        if item.is_some() then
            let event = item.unwrap()
            check(event.window.handle == view.surface.handle, "event belongs to this control")
            return event
        end if
        sleep_ms(5)
        tries = tries + 1
    end while
    panic("Timed out waiting for the mounted profile")
end fn

fn main() -> i32
    if nil.std.system::arg_count() != 5 then return 2 end if
    let provider = nil.std.system::arg(0)
    let directory = nil.std.system::arg(1)
    let port = Convert.try_to_i64(nil.std.system::arg(2)).unwrap()
    let mode = nil.std.system::arg(3)
    # The host owns a separate application lock until runtime teardown.
    let owner = acquire_file_lock(nil.std.system::arg(4), false).unwrap()
    let host = nil.std.ui::create_window("Dimension profile check", 480, 320).unwrap()
    let slot = create_column(window_root(host)).unwrap()
    check(set_expansion(slot, true, true).unwrap(), "expand slot")
    # Refusal must leave the slot available. The provider owns path validation.
    check(mount_profile_html(provider, slot, directory + "/missing").is_error(), "missing profile")
    let mounted = mount_profile_html(provider, slot, directory)
    if mounted.is_error() then panic(mounted.unwrap_error()) end if
    let view = mounted.unwrap()
    check(mount_profile_html(provider, slot, directory).is_error(), "occupied slot")
    check(not view.ready and not view.closed and not view.terminal and view.pending == 0, "initial state")
    check(load_local(view, port, "/premature").is_error(), "load before Ready")
    let ready = next_event(view)
    match ready.kind
        nilwebview::EventKind.Ready -> check(view.ready, "ready state")
        _ -> panic("Profile failed to initialize: " + ready.detail)
    end match
    check(show_html(view).unwrap() and nil.std.ui::show_window(host).unwrap(), "show profile")
    let started = load_local(view, port, "/profile").unwrap()
    check(load_local(view, port, "/overlap").is_error() and view.pending == started, "overlap")
    let loaded = next_event(view)
    match loaded.kind
        nilwebview::EventKind.NavigationCompleted ->
            check(loaded.operation.unwrap().id == started and view.pending == 0, "load completion")
        _ -> panic("Profile load failed: " + loaded.detail)
    end match

    # Use fixed test strings only. No path or host argument becomes script.
    let mut script = ""
    if mode == "seed-a" then script = "if (localStorage.getItem('desk') !== null) return false; localStorage.setItem('desk','A'); return localStorage.getItem('desk') === 'A';"
    else if mode == "seed-b" then script = "if (localStorage.getItem('desk') !== null) return false; localStorage.setItem('desk','B'); return localStorage.getItem('desk') === 'B';"
    else if mode == "read-a" then script = "return localStorage.getItem('desk') === 'A';"
    else if mode == "read-b" then script = "return localStorage.getItem('desk') === 'B';"
    else panic("Unknown profile test step")
    end if
    let operation = evaluate_function(view.surface, script).unwrap()
    let result = next_event(view)
    match result.kind
        nilwebview::EventKind.ScriptCompleted ->
            check(result.operation.unwrap().id == operation.id and result.payload_json == "true", mode)
        _ -> panic("Profile script failed: " + result.detail)
    end match

    # A persistent website session does not opt the view into browser mode.
    let click = evaluate_function(view.surface, "document.querySelector('a').click(); return true;").unwrap()
    let mut requested = false
    let mut clicked = false
    while not clicked or not requested
        let event = next_event(view)
        match event.kind
            nilwebview::EventKind.NavigationRequested ->
                check(not requested and event.operation.is_none(), "unexpected link operation")
                check(event.payload_json == "\"" + local_address(port, "/unapproved").unwrap() + "\"", "link target")
                requested = true
            nilwebview::EventKind.ScriptCompleted ->
                check(not clicked and event.operation.unwrap().id == click.id and event.payload_json == "true", "click")
                clicked = true
            _ -> panic("Unexpected link event: " + event.detail)
        end match
    end while
    # In the final process, let the runtime tear down a still-mounted view.
    if mode != "read-b" then
        check(close_html(view).unwrap() and close_html(view).unwrap(), "idempotent close")
        check(view.closed and not view.ready and poll_html(view).is_error(), "closed control")
        check(load_local(view, port, "/closed").is_error(), "load after close")
        check(nil.std.ui::close_window(host).unwrap(), "release host")
    end if
    check(file_lock_is_held(owner).unwrap(), "application lock at return")
    println("Profile step passed " + mode)
    return 0
end fn
