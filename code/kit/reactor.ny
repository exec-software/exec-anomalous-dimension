# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module dimension_reactor

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import nil.std.nildata
import anomalous.application
import anomalous.dimension

fn fail(reason: text) -> i32
    write_error("dimension: " + reason + "\n")
    return 1
end fn

fn rows(parent: Value, key: text) -> array<Value>
    let group = field(parent, key)
    let mut result: array<Value> = []
    let mut i: i64 = 0
    if kind(group).unwrap_or("") != "array" then return result end if
    while array_get(group, i).unwrap().is_some()
        result.push(array_get(group, i).unwrap().unwrap())
        i = i + 1
    end while
    return result
end fn

fn main() -> i32
    let source = read_text(arg(0))
    if source.is_error() then return fail(source.unwrap_error()) end if
    let opened = open_application(source.unwrap())
    if opened.is_error() then return fail(opened.unwrap_error()) end if
    let root = opened.unwrap()
    let query = to_lower(trim(arg(1)))
    let hits = discover_modules(root, query)
    writeln(label(root, "title") + "  " + label(root, "version") + "  " + label(root, "id") + "  by " + label(root, "by"))
    for block in rows(root, "modules")
        let id = label(block, "id")
        if includes(hits, id) then
            let appearance = label(block, "kind")
            let form = if appearance == "" then "headless" else appearance end if
            let discovery = field(block, "discovery")
            writeln("  " + form + "  " + id + "  " + label(discovery, "description"))
            let panel = field(block, "settings")
            if label(panel, "action") != "" then
                writeln("    settings  " + label(panel, "route") + "  " + label(panel, "action") + "  " + label(panel, "title"))
            end if
            if appearance == "card" and not bool_value(field(block, "repeatable")).unwrap_or(true) then
                writeln("    launch  single")
            end if
            let specs = field(block, "properties")
            let mut i: i64 = 0
            while i < nil.std.nildata::size(specs).unwrap_or(0)
                let key = object_key(specs, i).unwrap().unwrap()
                let spec = field(specs, key)
                writeln("    property  " + key + "  " + label(spec, "type") + "  " + label(spec, "description"))
                i = i + 1
            end while
            for verb in rows(block, "verbs")
                writeln("    verb  " + label(verb, "id") + "  " + label(verb, "description"))
            end for
            for port in rows(block, "ports")
                writeln("    " + label(port, "direction") + "  " + label(port, "id") + "  " + entries(port, "accepts")[0])
            end for
        end if
    end for
    let first = select_view(root, "")
    for view in rows(root, "views")
        let id = label(view, "id")
        let title = label(view, "title")
        let mut found = query == "" or contains(to_lower(id + " " + title + " " + label(view, "description")), query)
        for tag in entries(view, "tags")
            if contains(to_lower(tag), query) then found = true end if
        end for
        if found then
            let marker = if label(first.unwrap(), "id") == id then " (default)" else "" end if
            writeln("  view  " + id + marker + "  " + title)
        end if
    end for
    return 0
end fn
