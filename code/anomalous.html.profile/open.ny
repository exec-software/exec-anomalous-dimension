# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.html.profile

import nil.std.core
import nil.std.text
import nil.std.ui.types
import nilwebview
import nilwebview.profile
import anomalous.html

# Only the host selects this private directory. The provider owns the
# directory checks and lock. Never retry a refusal with temporary storage.
pub fn mount_profile_html(provider: text, parent: Widget, directory: text) -> Result<html_control, text>
    if not starts_with(directory, "/") or directory == "/" then
        return Result.Error("Expected an absolute website profile directory")
    end if
    let configured = configure(provider)
    if configured.is_error() then return Result.Error(configured.unwrap_error()) end if
    let created = mount_profile_view(parent, directory)
    if created.is_error() then return Result.Error(created.unwrap_error()) end if
    return Result.Ok(html_control {
        surface: created.unwrap(), ready: false, pending: 0, terminal: false, closed: false
    })
end fn
