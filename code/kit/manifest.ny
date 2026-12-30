# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.dimension

import nil.std.core
import nil.std.nildata
import nil.std.text

# Each open owns one validated snapshot. Class references share the same
# lifetime. No kernel authority or callable pointer is stored in the snapshot.
pub class dimension_handle
    encoded: text
    error: text

    pub fn close(self)
        self.encoded = ""
    end fn

    pub fn describe(self) -> Result<Value, text>
        if self.encoded == "" then return Result.Error("dimension closed") end if
        return from_json(self.encoded)
    end fn

    pub fn reflect(self, member: text) -> text
        let view = self.describe()
        if view.is_error() then return "closed" end if
        let reach = field(view.unwrap(), "reach")
        for group in ["proven", "specified"]
            if includes(entries(reach, group), member) then return group end if
        end for
        return "unknown"
    end fn
end class

# An absent field and a null field both fail the required type checks below.
pub fn field(parent: Value, key: text) -> Value
    let slot = object_get(parent, key)
    if slot.is_error() then return null_value().unwrap() end if
    return slot.unwrap().unwrap_or(null_value().unwrap())
end fn

pub fn label(parent: Value, key: text) -> text
    return text_value(field(parent, key)).unwrap_or("")
end fn

pub fn includes(items: array<text>, needle: text) -> bool
    for item in items
        if item == needle then return true end if
    end for
    return false
end fn

pub fn entries(parent: Value, key: text) -> array<text>
    let data = field(parent, key)
    let mut result: array<text> = []
    if kind(data).unwrap_or("") != "array" then return result end if
    let count = size(data).unwrap()
    let mut i: i64 = 0
    while i < count
        let value = array_get(data, i).unwrap().unwrap()
        result.push(text_value(value).unwrap_or(""))
        i = i + 1
    end while
    return result
end fn

fn matches(value: text, pattern: text) -> bool
    let compiled = compile_pattern(pattern)
    if compiled.is_error() then return false end if
    let found = full_match(compiled.unwrap(), value)
    if found.is_error() then return false end if
    return found.unwrap().is_some()
end fn

fn clean(value: text) -> bool
    return not is_blank(value) and matches(value, "[^\\x01-\\x1f\\x7f]+")
end fn

fn validate_keys(data: Value, keys: array<text>) -> text
    if kind(data).unwrap() != "object" then return "expected an object" end if
    let count = size(data).unwrap()
    let mut i: i64 = 0
    while i < count
        let key = object_key(data, i)
        if key.is_error() then return "invalid key" end if
        if not includes(keys, key.unwrap().unwrap()) then return "unrecognized key" end if
        i = i + 1
    end while
    return ""
end fn

fn validate_list(data: Value, key: text, pattern: text, required: bool) -> text
    let values = field(data, key)
    if kind(values).unwrap() != "array" then return key + " must be an array" end if
    let count = size(values).unwrap()
    if required and count == 0 then return key + " cannot be empty" end if
    if count > 256 then return key + " exceeds 256 entries" end if
    let mut seen: array<text> = []
    for value in entries(data, key)
        if not clean(value) then return key + " needs nonblank single-line text" end if
        if pattern != "" and not matches(value, pattern) then return "invalid entry in " + key end if
        if includes(seen, value) then return "duplicate entry in " + key end if
        seen.push(value)
    end for
    return ""
end fn

fn validate(root: Value, expected_name: text) -> text
    let problem = validate_keys(root, ["schema", "name", "title", "version", "opens", "reach", "languages", "interop"])
    if problem != "" then return problem end if
    if label(root, "schema") != "anomalous.dimension.v1" then return "unsupported schema" end if
    let valid_name = expected_name == "anomalous.html.profile" or matches(expected_name, "anomalous[.][a-z][a-z0-9_]*")
    if not valid_name or label(root, "name") != expected_name then
        return "dimension name mismatch"
    end if
    if not clean(label(root, "title")) then return "invalid title" end if
    if not matches(label(root, "version"), "v[1-9][0-9]*(-rc[.][1-9][0-9]*)?") then
        return "invalid rolling version"
    end if
    let identifier = "[a-z][a-z0-9_]*"
    let mut issue = validate_list(root, "opens", identifier, true)
    if issue != "" then return issue end if
    issue = validate_list(root, "languages", "ny|matrix", true)
    if issue != "" then return issue end if
    issue = validate_list(root, "interop", "c|c[+][+]", false)
    if issue != "" then return issue end if

    # C++ shares the C header and the native symbol names.
    let interop = entries(root, "interop")
    if includes(interop, "c++") and not includes(interop, "c") then
        return "C++ interop requires the C binding"
    end if

    let reach = field(root, "reach")
    issue = validate_keys(reach, ["proven", "specified", "comment", "open"])
    if issue != "" then return "reach: " + issue end if
    if object_has(reach, "comment").unwrap() and not clean(label(reach, "comment")) then
        return "invalid reach comment"
    end if
    if object_has(reach, "open").unwrap() then
        issue = validate_list(reach, "open", "", false)
        if issue != "" then return issue end if
    end if
    for key in ["proven", "specified"]
        issue = validate_list(reach, key, identifier, false)
        if issue != "" then return issue end if
    end for
    let specified = entries(reach, "specified")
    for member in entries(reach, "proven")
        if includes(specified, member) then return member + " appears in both reach lists" end if
    end for
    return ""
end fn

fn parse_manifest(source: text, expected_name: text) -> Result<Value, text>
    if source.len() > 65536 then return Result.Error("manifest exceeds 64 KiB") end if
    let parsed = loads(source)
    if parsed.is_error() then return Result.Error(parsed.unwrap_error()) end if
    let root = parsed.unwrap()
    let issue = validate(root, expected_name)
    if issue != "" then return Result.Error(issue) end if
    return Result.Ok(root)
end fn

pub fn open_dimension(source: text, expected_name: text) -> dimension_handle
    let parsed = parse_manifest(source, expected_name)
    if parsed.is_error() then
        return dimension_handle { encoded: "", error: parsed.unwrap_error() }
    end if
    return dimension_handle { encoded: parsed.unwrap().encoded, error: "" }
end fn
