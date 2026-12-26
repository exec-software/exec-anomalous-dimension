# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.html_browser

import nil.std.core
import nil.std.system.std_sys
import nil.std.datetime.std_time
import nil.std.threading
import nilwebview
import nilweb.template.context
import anomalous.html

fn check(condition: bool, label: text)
    if not condition then panic("HTML control check failed: " + label) end if
end fn

# Poll the control itself, including for script results. A failed navigation
# or a stale event cannot count as the requested document becoming visible.
fn next_event(view: html_control) -> Event
    let deadline = nil.std.datetime::monotonic_milliseconds() + 35000
    while nil.std.datetime::monotonic_milliseconds() < deadline
        let result = poll_html(view)
        if result.is_error() then panic(result.unwrap_error()) end if
        let notification = result.unwrap()
        if notification.is_some() then
            let event = notification.unwrap()
            check(event.window.handle == view.surface.handle, "event belongs to this window")
            return event
        end if
        sleep_ms(5)
    end while
    panic("Timed out waiting for the HTML control")
end fn

fn check_operation(view: html_control, event: Event, expected: i64)
    check(event.operation.is_some(), "operation identity")
    let op = event.operation.unwrap()
    check(op.id == expected and op.window.handle == view.surface.handle, "operation and window match")
end fn

fn loaded(view: html_control, expected: i64)
    check(expected > 0 and view.pending == expected, "load is pending")
    let event = next_event(view)
    match event.kind
        EventKind.NavigationCompleted -> check_operation(view, event, expected)
        _ -> panic("Expected navigation completion: " + event.detail)
    end match
    check(view.pending == 0 and view.ready and not view.terminal, "ready after loading")
end fn

fn check_dom(view: html_control, script: text, label: text)
    let op = evaluate_function(view.surface, script).unwrap()
    let event = next_event(view)
    check_operation(view, event, op.id)
    match event.kind
        EventKind.ScriptCompleted -> check(event.payload_json == "true", label)
        _ -> panic("DOM check failed: " + event.detail)
    end match
end fn

fn check_loopback()
    check(local_address(1, "/").unwrap() == "http://127.0.0.1:1/", "lowest port")
    check(local_address(65535, "/a?q=1#b").unwrap() == "http://127.0.0.1:65535/a?q=1#b", "route and highest port")
    check(local_address(-1, "/").is_error(), "negative port")
    check(local_address(0, "/").is_error(), "port zero")
    check(local_address(65536, "/").is_error(), "oversized port")
    check(local_address(80, "").is_error(), "empty route")
    check(local_address(80, "https://example.invalid/").is_error(), "absolute URL")
    check(local_address(80, "//example.invalid/").is_error(), "network path")
    check(local_address(80, "/\\example.invalid/").is_error(), "backslash")
    check(local_address(80, "/a\nb").is_error(), "line break")
    check(local_address(80, "/a b").is_error(), "space")
    check(local_address(80, "/λ\nb").is_error(), "control byte after UTF-8")
end fn

fn main() -> i32
    check_loopback()
    let root = nil.std.system::arg(1)
    let view = open_html(nil.std.system::arg(0), "Anomalous HTML checks", 640, 480).unwrap()
    let handle = view.surface.handle
    check(not view.ready and not view.closed and view.pending == 0, "initializing")
    check(show_html(view).is_error(), "show before ready")
    check(load_document(view, "<p>Too soon</p>").is_error(), "load before ready")
    let first = next_event(view)
    match first.kind
        EventKind.Ready -> check(view.ready, "ready event enables loading")
        _ -> panic("Expected browser readiness: " + first.detail)
    end match
    check(show_html(view).unwrap(), "show ready window")

    let plain = load_document(view, "<!doctype html><h1>Inline content</h1>").unwrap()
    check(load_document(view, "<p>Overlap</p>").is_error(), "overlapping document")
    loaded(view, plain)
    check_dom(view, "return document.querySelector('h1').textContent === 'Inline content';", "plain HTML")

    let title = with_value(empty_context(), "title", "Lambda <b>α</b> & β")
    let model = with_value(title, "detail", "<em>Ready</em> & waiting")
    let rendered = load_nyhtml(view, root, "status.nyhtml", model).unwrap()
    check(rendered != plain, "new operation")
    loaded(view, rendered)
    check(view.surface.handle == handle, "same window")
    # Retain an actual DOM node so even a reload of identical content is observable.
    let heading = "const h=document.querySelector('h1'); window.savedHeading=h;"
    let detail = "const p=document.querySelector('[role=status]');"
    let title_check = "return document.title==='Lambda <b>α</b> & β' && h.textContent===document.title"
    let detail_check = " && p.textContent==='<em>Ready</em> & waiting' && !h.children.length && !p.children.length;"
    check_dom(view, heading + detail + title_check + detail_check, "escaped NYHTML model")

    check(load_nyhtml(view, root, "missing.nyhtml", model).is_error(), "missing template")
    check(load_nyhtml(view, root, "../status.nyhtml", model).is_error(), "template traversal")
    check(load_local(view, 80, "//127.0.0.1/").is_error(), "refused local route")
    check(view.pending == 0 and not view.terminal, "refusals do not start navigation")
    check_dom(view, "return window.savedHeading === document.querySelector('h1');", "original DOM retained")

    let last = load_document(view, "<p>Closing</p>").unwrap()
    check(view.pending == last, "new load after refusal")
    check(close_html(view).unwrap(), "close with a pending navigation")
    check(view.closed and not view.ready and view.pending == 0, "closed state")
    check(poll_html(view).is_error(), "poll after close")
    check(show_html(view).is_error(), "show after close")
    check(load_document(view, "<p>Closed</p>").is_error(), "load after close")
    check(close_html(view).unwrap(), "idempotent close")
    println("HTML and NYHTML browser checks passed")
    return 0
end fn
