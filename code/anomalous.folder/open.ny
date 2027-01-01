# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.folder

import nil.std.core
import nil.std.ui
import nil.std.text

# Keep the request on the owning UI thread. Aliases share a single terminal
# result. The window belongs to the host, even when it contains a WebView.
pub class folder_request
    surface: nil.std.ui::Window
    dialog: nil.std.ui::Widget
    pending: bool
    cancelling: bool
end class

pub struct folder_result
    status: text
    path: text
end struct

pub fn request_folder(surface: nil.std.ui::Window, title: text) -> Result<folder_request, text>
    if surface.handle <= 0 then return Result.Error("invalid_window") end if
    let started = choose_folder(surface, title)
    if started.is_error() then return Result.Error(started.unwrap_error()) end if
    let parent = nil.std.ui::Window { handle: surface.handle }
    let target = nil.std.ui::Widget { handle: started.unwrap().handle }
    return Result.Ok(folder_request { surface: parent, dialog: target, pending: true, cancelling: false })
end fn

# Withdraw interest before calling the provider. A queued selection cannot
# leak its path even when the dialog has already closed and dismissal fails.
pub fn cancel_folder(request: folder_request) -> Result<bool, text>
    if not request.pending or request.cancelling then return Result.Error("inactive_request") end if
    let mut held = request
    held.cancelling = true
    return dismiss_dialog(held.dialog)
end fn

# Only local absolute UTF-8 paths are representable. Preserve spelling,
# including spaces. The host must check the actual directory at use time.
fn local_path(path: text) -> bool
    if not starts_with(path, "/") then return false end if
    let mut i: i64 = 1
    while i < path.len()
        let lead = byte_at(path, i)
        if lead == 0 then return false end if
        i = i + 1
        if lead >= 128 then
            if lead < 194 or lead > 244 or i == path.len() then return false end if
            let second = byte_at(path, i)
            if (lead == 224 and second < 160) or (lead == 237 and second >= 160) or
               (lead == 240 and second < 144) or (lead == 244 and second >= 144) then return false end if
            let mut extra: i64 = 1
            if lead >= 224 then extra = 2 end if
            if lead >= 240 then extra = 3 end if
            if extra > path.len() - i then return false end if
            while extra > 0
                let next_byte = byte_at(path, i)
                if next_byte < 128 or next_byte > 191 then return false end if
                i = i + 1
                extra = extra - 1
            end while
        end if
    end while
    return true
end fn

pub fn finish_folder(request: folder_request, notification: nil.std.ui::Event) -> Result<folder_result, text>
    if not request.pending then return Result.Error("inactive_request") end if
    if not is_dialog_result(notification) or notification.window.handle != request.surface.handle or
       not event_for(notification, request.dialog) then return Result.Error("unrelated_event") end if
    let mut held = request
    held.pending = false
    if held.cancelling or not notification.checked or notification.content == "" then
        return Result.Ok(folder_result { status: "cancelled", path: "" })
    end if
    if not local_path(notification.content) then return Result.Error("invalid_folder_path") end if
    return Result.Ok(folder_result { status: "selected", path: notification.content })
end fn
