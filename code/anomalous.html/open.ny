# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.html

import nil.std.core
import nil.std.text
import nilwebview
import nilwebview.mount
import nil.std.ui.types
import nilweb.template.context
import nilweb.template.render

# One UI-thread owner, one native view. Keep it across page changes.
# A load completes only on the matching operation, never on a page message.
pub struct html_control
    surface: nilwebview::Window
    ready: bool
    pending: i64
    terminal: bool
    closed: bool
end struct

pub fn open_html(provider: text, title: text, width: i64, height: i64) -> Result<html_control, text>
    let configured = configure(provider)
    if configured.is_error() then return Result.Error(configured.unwrap_error()) end if
    return new_control(create_window(title, width, height))
end fn

# The caller owns the UI window. Dedicated rows and columns can be reused
# after close_html. Destroying the parent also invalidates the browser handle.
pub fn mount_html(provider: text, parent: Widget) -> Result<html_control, text>
    let configured = configure(provider)
    if configured.is_error() then return Result.Error(configured.unwrap_error()) end if
    return new_control(mount_view(parent))
end fn

fn new_control(created: Result<nilwebview::Window, text>) -> Result<html_control, text>
    if created.is_error() then return Result.Error(created.unwrap_error()) end if
    return Result.Ok(html_control {
        surface: created.unwrap(), ready: false, pending: 0, terminal: false, closed: false
    })
end fn

fn unavailable(view: html_control) -> text
    if view.closed then return "HTML control is closed" end if
    if view.terminal then return "HTML control must be closed" end if
    if not view.ready then return "HTML control is initializing" end if
    return ""
end fn

pub fn show_html(view: html_control) -> Result<bool, text>
    let issue = unavailable(view)
    if issue != "" then return Result.Error(issue) end if
    return show_window(view.surface)
end fn

fn begin_load(view: html_control, content: text, by_address: bool) -> Result<i64, text>
    let issue = unavailable(view)
    if issue != "" then return Result.Error(issue) end if
    if view.pending != 0 then return Result.Error("A document is already loading") end if
    let mut target = view
    if by_address then
        let started = navigate(view.surface, content)
        if started.is_error() then return Result.Error(started.unwrap_error()) end if
        target.pending = started.unwrap().id
    else
        let started = load_html(view.surface, content)
        if started.is_error() then return Result.Error(started.unwrap_error()) end if
        target.pending = started.unwrap().id
    end if
    return Result.Ok(target.pending)
end fn

# Inline HTML has no server origin. Only pass application-owned documents.
pub fn load_document(view: html_control, html: text) -> Result<i64, text>
    return begin_load(view, html, false)
end fn

# Take a numeric port and an origin-relative route. The caller must have
# verified the identity and readiness of its own server before connecting.
pub fn local_address(port: i64, route: text) -> Result<text, text>
    if port < 1 or port > 65535 then return Result.Error("Invalid loopback port") end if
    if not starts_with(route, "/") or starts_with(route, "//") then
        return Result.Error("Expected one origin-relative path")
    end if
    let mut i: i64 = 0
    while i < route.len()
        let octet = byte_at(route, i)
        if octet <= 32 or octet == 92 or octet == 127 then
            return Result.Error("Invalid loopback path")
        end if
        i = i + 1
    end while
    return Result.Ok("http://127.0.0.1:" + Convert.i64_to_text(port) + route)
end fn

pub fn load_local(view: html_control, port: i64, route: text) -> Result<i64, text>
    let address = local_address(port, route)
    if address.is_error() then return Result.Error(address.unwrap_error()) end if
    return begin_load(view, address.unwrap(), true)
end fn

# The host explicitly approves one destination. Only normalize the scheme.
# The provider checks the URI and retains its normal redirect policy.
pub fn load_web(view: html_control, address: text) -> Result<i64, text>
    if address.len() < 8 or address.len() > 1048576 then
        return Result.Error("Expected an absolute HTTP or HTTPS address")
    end if
    let mut scheme = ""
    if to_lower(address.substr(0, 7)) == "http://" then
        scheme = "http://"
    else if to_lower(address.substr(0, 8)) == "https://" then
        scheme = "https://"
    else
        return Result.Error("Expected an absolute HTTP or HTTPS address")
    end if
    let start = scheme.len()
    if start == address.len() or contains(":/?#@", address.substr(start, 1)) then
        return Result.Error("Missing web host")
    end if
    return begin_load(view, scheme + address.substr(start, address.len() - start), true)
end fn

# Copy the provider event to the host. The control never follows a requested
# navigation or interprets a page message as permission to perform an action.
pub fn poll_html(view: html_control) -> Result<Option<nilwebview::Event>, text>
    if view.closed or view.terminal then return Result.Error(unavailable(view)) end if
    let mut state = view
    let result = poll_event(view.surface)
    if result.is_error() then
        state.terminal = true
        return Result.Error(result.unwrap_error())
    end if
    let pending = result.unwrap()
    if pending.is_none() then return Result.Ok(pending) end if
    let event = pending.unwrap()
    match event.failure_kind
        FailureKind.Timeout -> state.terminal = true
        _ -> state.terminal = false
    end match
    let mut completion = false
    match event.kind
        nilwebview::EventKind.Ready -> state.ready = true
        nilwebview::EventKind.InitializationFailed -> state.terminal = true
        nilwebview::EventKind.ProviderFailed -> state.terminal = true
        nilwebview::EventKind.CloseRequested -> state.terminal = true
        nilwebview::EventKind.NavigationCompleted -> completion = true
        nilwebview::EventKind.NavigationFailed -> completion = true
        _ -> return Result.Ok(pending)
    end match
    if completion then
        if event.operation.is_none() then
            state.terminal = true
            return Result.Error("Document completion lacks an operation")
        end if
        let op = event.operation.unwrap()
        if view.pending == 0 or op.window.handle != view.surface.handle or op.id != view.pending then
            state.terminal = true
            return Result.Error("Unexpected document completion")
        end if
        state.pending = 0
    end if
    return Result.Ok(pending)
end fn

pub fn close_html(view: html_control) -> Result<bool, text>
    if view.closed then return Result.Ok(true) end if
    let mut state = view
    state.terminal = true
    let closed = close_window(view.surface)
    if closed.is_error() then return Result.Error(closed.unwrap_error()) end if
    state.closed = true
    state.ready = false
    state.pending = 0
    return Result.Ok(true)
end fn

# Application-owned templates under a trusted root. Hand only the completed
# HTML to the browser. Template errors leave the currently displayed page up.
pub fn load_nyhtml(view: html_control, root: text, name: text, model: render_context) -> Result<i64, text>
    let issue = unavailable(view)
    if issue != "" then return Result.Error(issue) end if
    if view.pending != 0 then return Result.Error("A document is already loading") end if
    let page = render_isolated(name, model, root)
    if not page.rendered then return Result.Error(page.complaint) end if
    return load_document(view, page.text_out)
end fn
