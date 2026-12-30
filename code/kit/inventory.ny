# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module dimension_inventory

import nil.std.core
import nil.std.io
import nil.std.system
import anomalous.inventory

fn fail(reason: text) -> i32
    write_error("dimension: " + reason + "\n")
    return 1
end fn

# Offline inspection only. Never create, repair or restore an installation.
fn main() -> i32
    let opened = open_inventory(arg(0), arg(1), false)
    if opened.status != "ok" then return fail(opened.status) end if
    let result = inspect_inventory(opened.host)
    let closed = close_inventory(opened.host)
    if closed.is_error() then return fail(closed.unwrap_error()) end if
    if result.is_error() then return fail(result.unwrap_error()) end if
    let state = result.unwrap()
    writeln("inventory\t" + state.scope_id + "\t" + Convert.i64_to_text(state.revision) + "\t" + state.digest)
    for row in state.entries
        writeln("package\t" + row.package_id + "\t" + row.package_version + "\t" +
            row.store_id + "\t" + row.object_id + "\t" + Convert.i64_to_text(row.object_version) +
            "\t" + row.artifact_sha256 + "\t" + row.declaration_sha256)
    end for
    return 0
end fn
