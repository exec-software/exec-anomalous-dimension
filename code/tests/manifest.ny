# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.manifest
import nil.std.core
import nil.std.io
import nil.std.text
import anomalous.dimension

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn invalid(source: text, old: text, replacement: text)
    let changed = replace_first(source, old, replacement)
    require(changed != source, "ineffective mutation: " + old)
    let bad = open_dimension(changed, "anomalous.rite")
    require(bad.error != "", "accepted invalid manifest: " + replacement)
    require(bad.reflect("console_write") == "closed", "invalid manifest was open")
end fn

fn main() -> i32
    let source = read_text("code/anomalous.rite/dimension.nildata").unwrap()
    let a = open_dimension(source, "anomalous.rite")
    let alias = a
    let b = open_dimension(source, "anomalous.rite")
    require(a.error == "" and b.error == "", "cannot open the rite manifest")
    require(label(a.describe().unwrap(), "version") == "v1", "wrong version")
    require(a.reflect("console_write") == "proven", "missing proven member")
    require(a.reflect("port_declare") == "proven", "missing port declaration")
    require(a.reflect("input_read") == "specified", "physical input was promoted")
    require(a.reflect("console") == "unknown", "partial match")
    alias.close()
    require(a.reflect("console_write") == "closed", "alias survived close")
    require(a.describe().is_error(), "closed snapshot readable")
    a.close()
    require(b.reflect("display_fill") == "proven", "close crossed independent opens")
    b.close()
    require(open_dimension(source, "anomalous.other").error != "", "wrong identity")
    require(open_dimension(repeat("a", 65537), "anomalous.rite").error != "", "size limit")
    invalid(source, "nildata 1", "nildata 2")
    invalid(source, "anomalous.dimension.v1", "anomalous.dimension.v2")
    invalid(source, "version is \"v1\"", "version is \"v1.0.0\"")
    invalid(source, "title is", "unknown is")
    invalid(source, "title is", "title is \"twice\"\n  title is")
    invalid(source, "kernel", "kernel\\ncontrol")
    invalid(source, "console_write", "console/write")
    invalid(source, "console_write", "task_yield")
    invalid(source, "console_write", "input_read")
    invalid(source, "item is \"input_read\"", "item is 10")
    invalid(source, "specified is an array", "missing is an array")
    invalid(source, "item is \"ny\"", "item is \"rust\"")
    invalid(source, "item is \"c\"", "item is \"other\"")
    invalid(source, "item is \"c\"", "comment is \"invalid in an array\"")
    invalid(source, "item is \"c++\"", "item is \"c+\"")
    invalid(source, "item is \"c\"", "")
    writeln("Manifest validation, reflection and close passed")
    return 0
end fn
