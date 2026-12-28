# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.profile_consumer
import nil.std.core
import nil.std.ui.types
import anomalous.html
import anomalous.html.profile

fn main() -> i32
    let slot = Widget { handle: 0 }
    for directory in ["", "relative", "/"]
        let invalid = mount_profile_html("", slot, directory)
        if invalid.is_ok() or invalid.unwrap_error() != "Expected an absolute website profile directory" then return 2 end if
    end for
    if mount_profile_html("", slot, "/profile").is_ok() then return 3 end if
    if local_address(7171, "/").unwrap() != "http://127.0.0.1:7171/" then return 4 end if
    println("Profile mount refused invalid inputs and exposed the base HTML control")
    return 0
end fn
