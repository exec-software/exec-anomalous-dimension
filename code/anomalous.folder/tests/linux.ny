# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.folder_linux

import nil.std.core
import nil.std.system.std_sys
import nil.std.threading
import nil.std.ui
import nilwebview
import anomalous.html
import anomalous.folder

fn check(ok: bool, label: text)
    if not ok then panic("Linux folder picker: " + label) end if
end fn

fn web_event(view: html_control) -> nilwebview::Event
    let mut tries: i64 = 0
    while tries < 5000
        let next = poll_html(view).unwrap()
        if next.is_some() then
            let event = next.unwrap()
            check(event.window.handle == view.surface.handle, "unrelated WebView")
            return event
        end if
        sleep_ms(5)
        tries = tries + 1
    end while
    panic("Timed out waiting for WebView")
end fn

fn load_note(view: html_control)
    let operation = load_document(view, "<!doctype html><title>Note</title><p>Selected note</p>").unwrap()
    let event = web_event(view)
    match event.kind
        nilwebview::EventKind.NavigationCompleted ->
            check(event.operation.unwrap().id == operation and view.pending == 0, "wrong document")
        _ -> panic("Document failed to load: " + event.detail)
    end match
end fn

fn dialog_event(surface: nil.std.ui::Window, view: html_control) -> nil.std.ui::Event
    let mut tries: i64 = 0
    while tries < 5000
        let ui = nil.std.ui::poll_event(surface).unwrap()
        if ui.is_some() then
            let event = ui.unwrap()
            check(not is_close_request(event), "unexpected window close")
            if is_dialog_result(event) then return event end if
        end if
        check(poll_html(view).unwrap().is_none() and view.ready and not view.terminal, "WebView changed")
        sleep_ms(5)
        tries = tries + 1
    end while
    panic("Timed out waiting for the GTK dialog")
end fn

fn main() -> i32
    if nil.std.system::arg_count() != 2 then return 2 end if
    let provider = nil.std.system::arg(0)
    let expected = nil.std.system::arg(1)
    let open_surface = nil.std.ui::create_window("Dimension folder test", 640, 480)
    if open_surface.is_error() then panic("Failed to open surface: " + open_surface.unwrap_error()) end if
    let surface = open_surface.unwrap()
    let open_slot = create_column(window_root(surface))
    if open_slot.is_error() then panic("Failed to open slot: " + open_slot.unwrap_error()) end if
    let slot = open_slot.unwrap()
    check(set_expansion(slot, true, true).unwrap(), "expand WebView")
    let open_view = mount_html(provider, slot)
    if open_view.is_error() then panic("Failed to open view: " + open_view.unwrap_error()) end if
    let view = open_view.unwrap()
    let ready = web_event(view)
    match ready.kind
        nilwebview::EventKind.Ready -> check(view.ready, "WebView not ready")
        _ -> panic("WebView initialization failed: " + ready.detail)
    end match
    check(show_html(view).unwrap(), "show WebView")
    load_note(view)
    check(nil.std.ui::show_window(surface).unwrap(), "show window")

    # Escape on a real picker supplies a stale event for the next dialog.
    let open_first = request_folder(surface, "Dimension cancel folder")
    if open_first.is_error() then panic("Failed to open first: " + open_first.unwrap_error()) end if
    let first = open_first.unwrap()
    let old = dialog_event(surface, view)
    check(not old.checked and old.content == "", "GTK cancellation flag")
    let cancelled = finish_folder(first, old).unwrap()
    check(cancelled.status == "cancelled" and cancelled.path == "", "user cancellation")
    check(finish_folder(first, old).is_error(), "replayed cancellation")

    let second = request_folder(surface, "Dimension select folder").unwrap()
    check(not event_for(old, second.dialog) and finish_folder(second, old).is_error(), "wrong dialog")
    let event = dialog_event(surface, view)
    check(event_for(event, second.dialog) and event.window.handle == surface.handle, "wrong picker")
    check(event.checked, "GTK accepted path missing acceptance flag")
    let selected = finish_folder(second, event).unwrap()
    check(selected.status == "selected" and selected.path == expected, "wrong absolute folder")
    check(finish_folder(second, event).is_error(), "replayed selection")

    let third = request_folder(surface, "Dimension dismiss folder").unwrap()
    check(cancel_folder(third).unwrap(), "host cancellation")
    let dismissed = dialog_event(surface, view)
    check(not dismissed.checked and dismissed.content == "", "GTK dismissal flag")
    let result = finish_folder(third, dismissed).unwrap()
    check(result.status == "cancelled" and result.path == "", "host dismissal event")
    # GTK has closed this dialog. Withdraw interest before dispatching its
    # already delivered reply. The failed dismissal must not reveal a path.
    let late = request_folder(surface, "Dimension late folder").unwrap()
    let pending = dialog_event(surface, view)
    check(pending.checked and pending.content == expected and event_for(pending, late.dialog), "late reply")
    let alias = late
    check(cancel_folder(alias).is_error() and late.cancelling, "withdrawal after native completion")
    check(cancel_folder(late).is_error(), "withdrawal replay")
    let withheld = finish_folder(late, pending).unwrap()
    check(withheld.status == "cancelled" and withheld.path == "", "disclosed withdrawn selection")
    check(finish_folder(alias, pending).is_error(), "withdrawn result replay")
    # The same WebKit child must still be usable after all four dialogs.
    load_note(view)
    check(close_html(view).unwrap() and nil.std.ui::close_window(surface).unwrap(), "release window")
    println("Mounted WebView and GTK folder checks passed")
    return 0
end fn
