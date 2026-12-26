# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.reflect
import anomalous.dimension
import nil.std.core
import nil.std.io

fn main() -> i32
    let source = read_text("code/anomalous.rite/dimension.nildata")
    if source.is_error() then return 1 end if
    let opened = open_dimension(source.unwrap(), "anomalous.rite")
    if opened.error != "" then
        write_error(opened.error)
        return 1
    end if
    writeln(opened.reflect("display_fill"))
    opened.close()
    return 0
end fn
