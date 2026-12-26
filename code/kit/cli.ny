# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module dimension_cli

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import nil.std.nildata
import anomalous.dimension

fn fail(message: text) -> i32
    write_error("dimension: " + message + "\n")
    return 1
end fn

# Match the compiler's checked surface in both directions. A private function
# or host declaration is never evidence that a public binding exists.
fn check_exports(root: Value, path: text) -> text
    let source = read_text(path)
    if source.is_error() then return "missing compiler analysis" end if
    let report = from_json(source.unwrap())
    if report.is_error() then return "invalid compiler analysis" end if
    let reflection = field(report.unwrap(), "reflection")
    if not bool_value(field(report.unwrap(), "success")).unwrap_or(false) or
       not bool_value(field(reflection, "semantic_checked")).unwrap_or(false) or
       bool_value(field(reflection, "truncated")).unwrap_or(true) then
        return "expected complete, checked compiler reflection"
    end if
    let module_prefix = replace(label(root, "name"), ".", "::") + "::"
    let expected = entries(field(root, "reach"), "proven")
    let declarations = field(reflection, "declarations")
    let mut seen: array<text> = []
    let mut i: i64 = 0
    while true
        let slot = array_get(declarations, i)
        if slot.is_error() then return "invalid compiler declarations" end if
        if slot.unwrap().is_none() then break end if
        let declaration = slot.unwrap().unwrap()
        if label(declaration, "kind") == "function" and bool_value(field(declaration, "is_public")).unwrap_or(false) then
            let name = label(declaration, "name")
            if label(declaration, "qualified_name") != module_prefix + name then return "wrong module for " + name end if
            if not includes(expected, name) then return "unlisted public function " + name end if
            seen.push(name)
        end if
        i = i + 1
    end while
    for name in expected
        if not includes(seen, name) then return "missing public function " + name end if
    end for
    return ""
end fn

fn show(root: Value)
    let reach = field(root, "reach")
    writeln(label(root, "name") + " " + label(root, "version") + "  " + label(root, "title"))
    if label(reach, "comment") != "" then writeln(label(reach, "comment")) end if
    for key in ["opens", "languages", "interop", "proven", "specified", "open"]
        let group = if key == "opens" or key == "languages" or key == "interop" then root else reach end if
        for item in entries(group, key)
            writeln("  " + key + "  " + item)
        end for
    end for
end fn

fn process(command: text, member: text, analysis: text, name: text, version: text) -> i32
    let base = "code/" + name + "/"
    let source = read_text(base + "dimension.nildata")
    if source.is_error() then return fail(name + ": cannot read manifest") end if
    let opened = open_dimension(source.unwrap(), name)
    if opened.error != "" then return fail(name + ": " + opened.error) end if
    let root = opened.describe().unwrap()
    if label(root, "version") != version then
        opened.close()
        return fail(name + ": version differs from catalog pin " + version)
    end if
    let mut status: i32 = 0
    if command == "check" then
        let issue = check_exports(root, analysis + "/" + name + ".json")
        if issue != "" then
            status = fail(name + ": " + issue)
        else if includes(entries(root, "interop"), "c") != exists(base + "open.h") then
            status = fail(name + ": C interop and open.h disagree")
        else
            writeln("checked " + name)
        end if
    else if command == "reach" then
        let answer = opened.reflect(member)
        writeln(answer)
        if answer == "unknown" then status = 1 end if
    else if command == "json" then
        writeln(to_json(root).unwrap())
    else if command == "show" then
        show(root)
    else
        writeln(name + " " + label(root, "version") + "  " + label(root, "title"))
    end if
    opened.close()
    return status
end fn

fn main() -> i32
    if arg_count() < 5 or arg_count() % 2 != 1 then return fail("no dimensions selected") end if
    let mut i: i64 = 3
    while i < arg_count()
        let status = process(arg(0), arg(1), arg(2), arg(i), arg(i + 1))
        if status != 0 then return status end if
        i = i + 2
    end while
    return 0
end fn
