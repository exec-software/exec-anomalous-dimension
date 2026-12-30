# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.html_browser

import nil.std.core
import nil.std.system.std_sys
import nil.std.threading
import nil.std.ui
import nilwebview
import nilweb.template.context
import anomalous.html

fn check(condition: bool, label: text)
    if not condition then panic("HTML control check failed: " + label) end if
end fn

# Poll the control itself, including for script results. A failed navigation
# or a stale event cannot count as the requested document becoming visible.
fn next_event(view: html_control) -> nilwebview::Event
    let mut attempts: i64 = 0
    while attempts < 7000
        attempts = attempts + 1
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

fn check_operation(view: html_control, event: nilwebview::Event, expected: i64)
    check(event.operation.is_some(), "operation identity")
    let op = event.operation.unwrap()
    check(op.id == expected and op.window.handle == view.surface.handle, "operation and window match")
end fn

fn loaded(view: html_control, expected: i64)
    check(expected > 0 and view.pending == expected, "load is pending")
    let event = next_event(view)
    match event.kind
        nilwebview::EventKind.NavigationCompleted -> check_operation(view, event, expected)
        _ -> panic("Expected navigation completion: " + event.detail)
    end match
    check(view.pending == 0 and view.ready and not view.terminal, "ready after loading")
end fn

fn check_dom(view: html_control, script: text, label: text)
    let op = evaluate_function(view.surface, script).unwrap()
    let event = next_event(view)
    check_operation(view, event, op.id)
    match event.kind
        nilwebview::EventKind.ScriptCompleted -> check(event.payload_json == "true", label)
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

fn check_request(event: nilwebview::Event, destination: text)
    check(event.operation.is_none(), "page request has no host operation")
    check(event.payload_json == "\"" + destination + "\"", "requested destination")
end fn

fn check_web(view: html_control, port: i64, secure: text)
    let base = local_address(port, "/").unwrap()
    let host = "127.0.0.1:" + Convert.i64_to_text(port)
    let first = load_web(view, "hTTp://" + host + "/Start?q=A%20B#Keep").unwrap()
    check(load_web(view, base + "overlap").is_error(), "web overlap")
    check(load_document(view, "overlap").is_error(), "inline overlap")
    check(load_local(view, port, "/overlap").is_error(), "local overlap")
    check(view.pending == first, "overlap preserved the original operation")
    loaded(view, first)
    check_dom(view, "return document.title==='Photon' && location.pathname==='/Start' && location.search==='?q=A%20B' && location.hash==='#Keep';", "explicit HTTP page")

    let redirect = load_web(view, base + "redirect").unwrap()
    let mut requested = false
    let mut cancelled = false
    while not requested or not cancelled
        let event = next_event(view)
        match event.kind
            nilwebview::EventKind.NavigationRequested ->
                check(not requested, "duplicate redirect")
                check_request(event, base + "follow")
                if not cancelled then check(view.pending == redirect, "request completed a load") end if
                requested = true
            nilwebview::EventKind.NavigationFailed ->
                check(not cancelled, "duplicate cancellation")
                check_operation(view, event, redirect)
                match event.failure_kind
                    FailureKind.Cancelled -> cancelled = true
                    _ -> panic("Expected redirect cancellation")
                end match
            _ -> panic("Unexpected redirect event: " + event.detail)
        end match
    end while
    check(view.pending == 0 and not view.terminal, "redirect released control")
    loaded(view, load_local(view, port, "/local").unwrap())
    check_dom(view, "return location.pathname==='/local';", "local after redirect")
    loaded(view, load_web(view, base + "follow").unwrap())
    check_dom(view, "return location.pathname==='/follow';", "explicit redirect approval")

    let tls = load_web(view, secure + "/untrusted").unwrap()
    check(tls > 0 and view.pending == tls, "HTTPS started")
    let failure = next_event(view)
    check_operation(view, failure, tls)
    match failure.kind
        nilwebview::EventKind.NavigationFailed -> check(view.pending == 0 and not view.terminal, "TLS failure released control")
        _ -> panic("Expected untrusted TLS refusal")
    end match
    loaded(view, load_document(view, "<title>Recovered</title>").unwrap())
    check_dom(view, "return document.title==='Recovered';", "new load after TLS refusal")
end fn

fn check_embedded_web(child: html_control, base: text)
    loaded(child, load_web(child, base + "embedded").unwrap())
    # A link in a mounted app asks the host. It never changes the document.
    let script = evaluate_function(child.surface, "document.querySelector('a').click(); return true;").unwrap()
    # A provider-owned script operation also blocks navigation. A synchronous
    # provider refusal must leave the control's document slot empty.
    check(load_web(child, base + "overlap").is_error() and child.pending == 0, "provider busy")
    let mut requested = false
    let mut clicked = false
    while not requested or not clicked
        let event = next_event(child)
        match event.kind
            nilwebview::EventKind.NavigationRequested ->
                check(not requested, "duplicate link request")
                check_request(event, base + "page-request")
                requested = true
            nilwebview::EventKind.ScriptCompleted ->
                check_operation(child, event, script.id)
                check(not clicked and event.payload_json == "true", "click dispatched once")
                clicked = true
            _ -> panic("Unexpected link event: " + event.detail)
        end match
    end while
    check(child.pending == 0 and not child.terminal, "page request started no operation")
    check_dom(child, "return location.pathname==='/embedded';", "link retained embedded page")
end fn

# Two concurrent scripts each produce a message and an operation result.
# Their order can vary, but neither event belongs in the other view's queue.
fn check_message(view: html_control, script: i64, expected: text)
    let mut delivered = false
    let mut completed = false
    while not delivered or not completed
        let event = next_event(view)
        match event.kind
            nilwebview::EventKind.PageMessage ->
                check(not delivered and event.operation.is_none(), "one message without a host operation")
                check(event.payload_json == expected, "message belongs to this control")
                delivered = true
            nilwebview::EventKind.ScriptCompleted ->
                check_operation(view, event, script)
                check(not completed and event.payload_json == "true", "paired script completion")
                completed = true
            _ -> panic("Unexpected message event: " + event.detail)
        end match
    end while
end fn

fn check_mount(provider: text, root: text, base: text)
    let host = nil.std.ui::create_window("Dimension HTML slot", 720, 540).unwrap()
    let parent = window_root(host)
    let column = create_column(parent).unwrap()
    let toolbar = create_row(column).unwrap()
    let slot = create_row(column).unwrap()
    check(set_expansion(column, true, true).unwrap(), "expand parent")
    check(set_expansion(slot, true, true).unwrap(), "expand slot")
    check(mount_html(provider, parent).is_error(), "window is not a dedicated slot")
    check(mount_html(provider, column).is_error(), "occupied column")
    let bar = mount_html(provider, toolbar).unwrap()
    let child = mount_html(provider, slot).unwrap()
    check(bar.surface.handle != child.surface.handle, "independent handles")
    check(mount_html(provider, slot).is_error(), "already mounted")
    check(create_label(slot, "collision").is_error(), "reserved slot rejects siblings")
    let ready = next_event(child)
    let bar_ready = next_event(bar)
    check(child.ready and bar.ready, "both controls ready")
    check(show_html(bar).unwrap(), "show toolbar")
    check(show_html(child).unwrap(), "show child")
    check(nil.std.ui::show_window(host).unwrap(), "show host")
    let title = with_value(empty_context(), "title", "A child <view>")
    let model = with_value(title, "detail", "Mounted")
    let bar_load = load_document(bar, "<title>Toolbar</title><button>Go</button>").unwrap()
    let child_load = load_nyhtml(child, root, "status.nyhtml", model).unwrap()
    loaded(child, child_load)
    check(bar.pending == bar_load, "polling the page left the toolbar pending")
    loaded(bar, bar_load)
    check_dom(child, "return document.title==='A child <view>' && innerWidth>0;", "mounted NYHTML")
    check_embedded_web(child, base)
    let page_script = evaluate_function(child.surface, "window.nilwebview.post('page'); return true;").unwrap()
    let bar_script = evaluate_function(bar.surface, "window.nilwebview.post('bar'); return true;").unwrap()
    check_message(bar, bar_script.id, "\"bar\"")
    check_message(child, page_script.id, "\"page\"")
    check_dom(bar, "return document.title==='Toolbar';", "page activity left toolbar intact")
    let repaint = load_document(bar, "<title>Still open</title>").unwrap()
    check(close_html(child).unwrap(), "close child, keep host")
    loaded(bar, repaint)
    check_dom(bar, "return document.title==='Still open';", "toolbar survived page closure")
    let replacement = mount_html(provider, slot).unwrap()
    check(replacement.surface.handle != child.surface.handle, "fresh child identity")
    let again = next_event(replacement)
    check(replacement.ready, "replacement ready")
    check(load_document(replacement, "<p>Pending</p>").is_ok(), "load during removal")
    check(close_html(bar).unwrap(), "retire toolbar independently")
    check(destroy_widget(column).unwrap(), "remove ancestor during load")
    check(poll_html(replacement).is_error(), "destroyed descendant cannot be polled")
    check(load_web(replacement, base).is_error(), "terminal child web load")
    check(mount_html(provider, slot).is_error(), "retired UI handle")
    let last = create_column(parent).unwrap()
    let final_view = mount_html(provider, last).unwrap()
    check(nil.std.ui::close_window(host).unwrap(), "close host before child")
    check(poll_html(final_view).is_error(), "window teardown retires mounted views")
    println("Mounted toolbar and page kept separate operations, messages and lifetimes")
end fn

fn main() -> i32
    check_loopback()
    let root = nil.std.system::arg(1)
    let port = Convert.try_to_i64(nil.std.system::arg(2)).unwrap()
    let base = local_address(port, "/").unwrap()
    let secure = nil.std.system::arg(3)
    let view = open_html(nil.std.system::arg(0), "Anomalous HTML checks", 640, 480).unwrap()
    let handle = view.surface.handle
    check(not view.ready and not view.closed and view.pending == 0, "initializing")
    check(show_html(view).is_error(), "show before ready")
    check(load_document(view, "<p>Too soon</p>").is_error(), "load before ready")
    check(load_web(view, base).is_error() and view.pending == 0, "web before ready")
    let first = next_event(view)
    match first.kind
        nilwebview::EventKind.Ready -> check(view.ready, "ready event enables loading")
        _ -> panic("Expected browser readiness: " + first.detail)
    end match
    check(show_html(view).unwrap(), "show ready window")

    let plain = load_document(view, "<!doctype html><h1>Inline content</h1>").unwrap()
    check(load_document(view, "<p>Overlap</p>").is_error(), "overlapping document")
    check(load_web(view, base).is_error() and view.pending == plain, "web during inline load")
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
    for invalid in ["", "relative", "//127.0.0.1/", "about:blank", "file:///tmp/index.html",
                    "data:text/plain,hi", "javascript:void(0)", "http://", "https://", "http:///empty",
                    "http://:80/", "https://?q=1", "https://#empty", base + "bad path",
                    base + "a\nb", base + "a\\b"]
        check(load_web(view, invalid).is_error(), "refused web address")
    end for
    check(view.pending == 0 and not view.terminal, "refusals do not start navigation")
    check_dom(view, "return window.savedHeading === document.querySelector('h1');", "original DOM retained")

    if nil.std.system::arg_count() == 5 then
        let trusted = nil.std.system::arg(4)
        loaded(view, load_web(view, trusted + "/trusted?mode=read#verified").unwrap())
        let target = "return location.protocol==='https:' && location.pathname==='/trusted'"
        let content = " && location.search==='?mode=read' && location.hash==='#verified' && document.title==='Photon';"
        check_dom(view, target + content, "trusted HTTPS document")
    end if
    check_web(view, port, secure)
    check(view.surface.handle == handle, "all loads reused the window")
    let last = load_document(view, "<title>Closing</title>").unwrap()
    check(view.pending == last, "new load after refusal")
    check(close_html(view).unwrap(), "close with a pending navigation")
    check(view.closed and not view.ready and view.pending == 0, "closed state")
    check(poll_html(view).is_error(), "poll after close")
    check(show_html(view).is_error(), "show after close")
    check(load_document(view, "<p>Closed</p>").is_error(), "load after close")
    check(load_web(view, base).is_error() and view.pending == 0, "web after close")
    check(close_html(view).unwrap(), "idempotent close")
    check_mount(nil.std.system::arg(0), root, base)
    println("Standalone and embedded HTML and NYHTML browser checks passed")
    return 0
end fn
