# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.html_client
import nil.std.core
import nilwebview
import anomalous.html
import anomalous.desk

fn main() -> i32
    if empty_strip().generation != 0 then return 5 end if
    let target = local_address(8080, "/lambda?q=1").unwrap()
    if target != "http://127.0.0.1:8080/lambda?q=1" then return 2 end if
    let closed = html_control { surface: nilwebview::Window { handle: 0 }, ready: false, pending: 0, terminal: true, closed: true }
    let refused = load_web(closed, target)
    if refused.is_ok() or refused.unwrap_error() != "HTML control is closed" then return 3 end if
    println("Staged HTML and desk checks passed")
    return 0
end fn
