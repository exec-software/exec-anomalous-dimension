# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.application

import nil.std.core
import nil.std.nildata
import nil.std.text

# Hosted declaration reader. The returned values are inspectable data, never
# handles to code, a principal, or a kernel grant.
pub struct module_plan
    package_id: text
    package_version: text
    module_id: text
    context_id: text
    instance_id: text
    surface: text
    requires: array<text>
    needs_port: bool
end struct

pub struct property_plan
    owner: module_plan
    property_name: text
    value_type: text
    description: text
end struct

pub struct port_plan
    owner: module_plan
    port_id: text
    direction: text
    content_type: text
end struct

pub struct invocation
    package_id: text
    module_id: text
    verb_id: text
    context_id: text
    instance_id: text
    requires: array<text>
    gives: text
    needs_port: bool
end struct

pub struct card_settings_plan
    title: text
    route: text
    package_version: text
    action: invocation
end struct

pub struct card_launch
    disposition: text
    owner: module_plan
end struct

fn member(row: Value, key: text) -> Value
    let slot = object_get(row, key)
    if slot.is_error() then return null_value().unwrap() end if
    return slot.unwrap().unwrap_or(null_value().unwrap())
end fn

fn has(row: Value, key: text) -> bool
    return object_has(row, key).unwrap_or(false)
end fn

fn string_at(row: Value, key: text) -> text
    return text_value(member(row, key)).unwrap_or("")
end fn

fn items(row: Value, key: text) -> array<Value>
    let data = member(row, key)
    let mut result: array<Value> = []
    if kind(data).unwrap_or("") != "array" then return result end if
    let count = size(data).unwrap()
    let mut i: i64 = 0
    while i < count
        result.push(array_get(data, i).unwrap().unwrap())
        i = i + 1
    end while
    return result
end fn

fn texts(row: Value, key: text) -> array<text>
    let mut result: array<text> = []
    for item in items(row, key)
        result.push(text_value(item).unwrap_or(""))
    end for
    return result
end fn

fn among(choices: array<text>, value: text) -> bool
    for choice in choices
        if choice == value then return true end if
    end for
    return false
end fn

fn fits(value: text, pattern: text) -> bool
    let found = full_match(compile_pattern(pattern).unwrap(), value)
    if found.is_error() then return false end if
    return found.unwrap().is_some()
end fn

fn identifier(value: text) -> bool
    return value.len() <= 64 and fits(value, "[a-z][a-z0-9_-]*([.][a-z][a-z0-9_-]*)*")
end fn

fn readable(value: text) -> bool
    return value.len() <= 512 and not is_blank(value) and fits(value, "[^\\x01-\\x1f\\x7f]+")
end fn

fn fields(row: Value, allowed: array<text>) -> bool
    if kind(row).unwrap_or("") != "object" then return false end if
    let count = size(row).unwrap()
    let mut i: i64 = 0
    while i < count
        if not among(allowed, object_key(row, i).unwrap().unwrap()) then return false end if
        i = i + 1
    end while
    return true
end fn

fn collection(row: Value, key: text, required: bool) -> bool
    if not has(row, key) then return not required end if
    let value = member(row, key)
    if kind(value).unwrap_or("") != "array" then return false end if
    let count = size(value).unwrap()
    return count <= 64 and (not required or count > 0)
end fn

fn words(row: Value, key: text, ids: bool) -> bool
    if not collection(row, key, false) then return false end if
    let mut seen: array<text> = []
    for word in texts(row, key)
        if not readable(word) or among(seen, word) then return false end if
        if ids and not identifier(word) then return false end if
        seen.push(word)
    end for
    return true
end fn

fn unique_ids(row: Value, key: text, required: bool) -> bool
    if not collection(row, key, required) then return false end if
    let mut seen: array<text> = []
    for child in items(row, key)
        let id = string_at(child, "id")
        if not identifier(id) or among(seen, id) then return false end if
        seen.push(id)
    end for
    return true
end fn

fn named(row: Value, key: text, id: text) -> Value
    for child in items(row, key)
        if string_at(child, "id") == id then return child end if
    end for
    return null_value().unwrap()
end fn

# Properties and verb arguments share a vocabulary. Reject unsupported
# specifiers instead of quietly weakening the input contract.
fn properties(row: Value, key: text) -> bool
    if not has(row, key) then return true end if
    let specs = member(row, key)
    if kind(specs).unwrap_or("") != "object" then return false end if
    let count = size(specs).unwrap()
    if count > 64 then return false end if
    let mut i: i64 = 0
    while i < count
        let name = object_key(specs, i).unwrap().unwrap()
        let spec = member(specs, name)
        if not identifier(name) or not fields(spec, ["type", "description"]) or
           not readable(string_at(spec, "description")) or
           not among(["string", "number", "boolean"], string_at(spec, "type")) then return false end if
        i = i + 1
    end while
    return true
end fn

fn describe_block(block: Value) -> text
    if not fields(block, ["id", "kind", "discovery", "ports", "verbs", "requires", "repeatable", "properties", "settings"]) then
        return "unsupported module field"
    end if
    if has(block, "kind") and not among(["card", "bar", "backdrop", "buffer"], string_at(block, "kind")) then
        return "invalid module kind"
    end if
    if has(block, "repeatable") and bool_value(member(block, "repeatable")).is_error() then return "invalid repeatable" end if
    if not properties(block, "properties") then return "invalid module properties" end if
    let info = member(block, "discovery")
    if not fields(info, ["title", "description", "keywords", "category"]) or
       not readable(string_at(info, "title")) or not readable(string_at(info, "description")) or
       not has(info, "keywords") or not words(info, "keywords", false) then return "invalid discovery" end if
    if has(info, "category") and not readable(string_at(info, "category")) then return "invalid category" end if
    if not unique_ids(block, "verbs", false) or not unique_ids(block, "ports", false) then
        return "invalid or duplicate verb or port id"
    end if
    let ports = items(block, "ports")
    let verbs = items(block, "verbs")
    if verbs.len() == 0 and ports.len() == 0 then return "expected at least one verb or port" end if
    if has(block, "requires") then
        let needs = member(block, "requires")
        if not fields(needs, ["capabilities", "requiresPort"]) or not words(needs, "capabilities", true) then
            return "invalid requirements"
        end if
        if has(needs, "requiresPort") then
            let port_needed = bool_value(member(needs, "requiresPort"))
            if port_needed.is_error() then return "invalid requiresPort" end if
            if port_needed.unwrap() and ports.len() == 0 then return "required port is absent" end if
        end if
    end if
    for verb in verbs
        if not fields(verb, ["id", "description", "requires", "gives", "takes"]) or
           not readable(string_at(verb, "description")) or not words(verb, "requires", true) then return "invalid verb" end if
        if not properties(verb, "takes") then return "invalid verb arguments" end if
        if has(verb, "gives") and not readable(string_at(verb, "gives")) then return "invalid return type" end if
    end for
    if has(block, "settings") then
        let panel = member(block, "settings")
        if string_at(block, "kind") != "card" or not fields(panel, ["title", "route", "action"]) or
           not readable(string_at(panel, "title")) or
           not among(["inline", "overlay", "uniscreen"], string_at(panel, "route")) then
            return "invalid card settings"
        end if
        let action = named(block, "verbs", string_at(panel, "action"))
        if string_at(action, "id") == "" or size(member(action, "takes")).unwrap_or(0) != 0 then
            return "card settings need a local verb without arguments"
        end if
    end if
    for port in ports
        if not fields(port, ["id", "title", "direction", "accepts"]) or not readable(string_at(port, "title")) or
           not among(["in", "out"], string_at(port, "direction")) or not words(port, "accepts", false) or
           texts(port, "accepts").len() != 1 then return "expected a typed input or output port" end if
    end for
    return ""
end fn

fn check_package(root: Value) -> text
    if not fields(root, ["schema", "id", "title", "description", "by", "version", "modules", "views"]) or
       string_at(root, "schema") != "anomalous.application.preview1" then return "unsupported application declaration" end if
    let id = string_at(root, "id")
    if not identifier(id) or not contains(id, ".") then return "expected a reverse-domain package id" end if
    for key in ["title", "description", "by", "version"]
        if not readable(string_at(root, key)) then return "invalid " + key end if
    end for
    if not unique_ids(root, "modules", true) then return "invalid, missing or duplicate module id" end if
    let mut cards: array<text> = []
    let mut dock = false
    for block in items(root, "modules")
        let name = string_at(block, "id")
        if not starts_with(name, id + ".") then return "module outside package namespace" end if
        let issue = describe_block(block)
        if issue != "" then return name + ": " + issue end if
        if string_at(block, "kind") == "bar" then
            if dock then return "one dock action per package" end if
            dock = true
        end if
        if string_at(block, "kind") == "card" then cards.push(name) end if
    end for
    if not unique_ids(root, "views", false) then return "invalid or duplicate view id" end if
    let mut chosen = false
    for view in items(root, "views")
        if not fields(view, ["id", "title", "description", "default", "tags", "lattice"]) or
           not readable(string_at(view, "title")) or not readable(string_at(view, "description")) or
           not words(view, "tags", false) then return "invalid shipped view" end if
        if has(view, "default") then
            let flag = bool_value(member(view, "default"))
            if flag.is_error() then return "invalid default flag" end if
            if flag.unwrap() and chosen then return "multiple default views" end if
            if flag.unwrap() then chosen = true end if
        end if
        let layout = member(view, "lattice")
        if string_at(layout, "arrangement") == "free" then
            return "invalid view layout (free positioning belongs to the host field). Declare a tile such as stack."
        end if
        if not fields(layout, ["arrangement", "modules"]) or
           not among(["stack", "columns", "grid", "hex"], string_at(layout, "arrangement")) or
           not collection(layout, "modules", true) or not words(layout, "modules", true) then return "invalid view layout" end if
        for target in texts(layout, "modules")
            if not among(cards, target) then return "view requires a declared card: " + target end if
        end for
    end for
    return ""
end fn

pub fn open_application(source: text) -> Result<Value, text>
    if source.len() > 65536 then return Result.Error("application declaration exceeds 64 KiB") end if
    let parsed = loads(source)
    if parsed.is_error() then return Result.Error(parsed.unwrap_error()) end if
    let issue = check_package(parsed.unwrap())
    if issue != "" then return Result.Error(issue) end if
    return parsed
end fn

# The entry chosen on a package drop. A specific view is an explicit choice.
pub fn select_view(application: Value, view_id: text) -> Result<Value, text>
    let views = items(application, "views")
    if views.len() == 0 then return Result.Error("package has no shipped views") end if
    for view in views
        if view_id == "" then
            if bool_value(member(view, "default")).unwrap_or(false) then return Result.Ok(view) end if
        else if string_at(view, "id") == view_id then
            return Result.Ok(view)
        end if
    end for
    if view_id == "" then return Result.Ok(views[0]) end if
    return Result.Error("unknown shipped view")
end fn

fn hit(row: Value, keys: array<text>, query: text) -> bool
    for key in keys
        if contains(to_lower(string_at(row, key)), query) then return true end if
    end for
    return false
end fn

fn block_hit(block: Value, query: text) -> bool
    let info = member(block, "discovery")
    if hit(member(block, "settings"), ["title"], query) then return true end if
    if hit(block, ["id"], query) or hit(info, ["title", "description", "category"], query) then return true end if
    for word in texts(info, "keywords")
        if contains(to_lower(word), query) then return true end if
    end for
    let specs = member(block, "properties")
    let mut i: i64 = 0
    while i < size(specs).unwrap_or(0)
        let key = object_key(specs, i).unwrap().unwrap()
        if contains(to_lower(key), query) or hit(member(specs, key), ["description"], query) then return true end if
        i = i + 1
    end while
    for verb in items(block, "verbs")
        if hit(verb, ["id", "description", "gives"], query) then return true end if
    end for
    for port in items(block, "ports")
        if hit(port, ["id", "title"], query) then return true end if
        for shape in texts(port, "accepts")
            if contains(to_lower(shape), query) then return true end if
        end for
    end for
    return false
end fn

# Return stable module IDs in declaration order, including headless modules.
pub fn discover_modules(application: Value, query: text) -> array<text>
    let needle = to_lower(trim(query))
    let all = needle == "" or hit(application, ["id", "title", "description", "by"], needle)
    let mut matches: array<text> = []
    for block in items(application, "modules")
        if all or block_hit(block, needle) then matches.push(string_at(block, "id")) end if
    end for
    return matches
end fn

# Compare two declarations from the same package or different packages.
# Compatibility has no effect on connection state or authority.
pub fn compatible_ports(producer: Value, output_module: text, output_port: text,
                        consumer: Value, input_module: text, input_port: text) -> bool
    let output = named(named(producer, "modules", output_module), "ports", output_port)
    let input = named(named(consumer, "modules", input_module), "ports", input_port)
    if string_at(output, "direction") != "out" or string_at(input, "direction") != "in" then return false end if
    let gives = texts(output, "accepts")
    let takes = texts(input, "accepts")
    if gives.len() != 1 or takes.len() != 1 then return false end if
    return gives[0] != "" and gives[0] == takes[0]
end fn

# Port-only cards and headless modules have the same identity. The host
# must still resolve the edition, authenticate the caller and check grants.
pub fn plan_module(application: Value, module_id: text, context_id: text,
                   instance_id: text) -> Result<module_plan, text>
    let issue = check_package(application)
    if issue != "" then return Result.Error(issue) end if
    return checked_module(application, module_id, context_id, instance_id)
end fn

# Internal only. Callers must have validated the entire declaration.
fn checked_module(application: Value, module_id: text, context_id: text,
                  instance_id: text) -> Result<module_plan, text>
    if not identifier(context_id) or not identifier(instance_id) then return Result.Error("invalid context or instance") end if
    let block = named(application, "modules", module_id)
    if string_at(block, "id") == "" then return Result.Error("unknown module") end if
    let needs = member(block, "requires")
    return Result.Ok(module_plan {
        package_id: string_at(application, "id"), package_version: string_at(application, "version"),
        module_id: module_id, context_id: context_id, instance_id: instance_id,
        surface: string_at(block, "kind"), requires: texts(needs, "capabilities"),
        needs_port: bool_value(member(needs, "requiresPort")).unwrap_or(false)
    })
end fn

# Resolve a public property declaration. No stored value or access mode
# comes from a package, even when the host elects to persist this property.
pub fn plan_property(application: Value, module_id: text, property_name: text,
                     context_id: text, instance_id: text) -> Result<property_plan, text>
    let owner = plan_module(application, module_id, context_id, instance_id)
    if owner.is_error() then return Result.Error(owner.unwrap_error()) end if
    let specs = member(named(application, "modules", module_id), "properties")
    if not has(specs, property_name) then return Result.Error("unknown property") end if
    let spec = member(specs, property_name)
    return Result.Ok(property_plan {
        owner: owner.unwrap(), property_name: property_name,
        value_type: string_at(spec, "type"), description: string_at(spec, "description")
    })
end fn

# Port names are local to the owning module. No endpoint or bond is created.
pub fn plan_port(application: Value, module_id: text, port_id: text,
                 context_id: text, instance_id: text) -> Result<port_plan, text>
    let owner = plan_module(application, module_id, context_id, instance_id)
    if owner.is_error() then return Result.Error(owner.unwrap_error()) end if
    let port = named(named(application, "modules", module_id), "ports", port_id)
    if string_at(port, "id") == "" then return Result.Error("unknown port") end if
    return Result.Ok(port_plan {
        owner: owner.unwrap(), port_id: port_id, direction: string_at(port, "direction"),
        content_type: texts(port, "accepts")[0]
    })
end fn

# Each verb can add requirements to those of the enclosing module.
pub fn plan_invocation(application: Value, module_id: text, verb_id: text,
                       context_id: text, instance_id: text) -> Result<invocation, text>
    let planned = plan_module(application, module_id, context_id, instance_id)
    if planned.is_error() then return Result.Error(planned.unwrap_error()) end if
    return checked_invocation(planned.unwrap(), named(application, "modules", module_id), verb_id)
end fn

fn checked_invocation(owner: module_plan, block: Value, verb_id: text) -> Result<invocation, text>
    let verb = named(block, "verbs", verb_id)
    if string_at(verb, "id") == "" then return Result.Error("unknown module or verb") end if
    let mut claims = owner.requires
    for claim in texts(verb, "requires")
        if not among(claims, claim) then claims.push(claim) end if
    end for
    return Result.Ok(invocation {
        package_id: owner.package_id, module_id: owner.module_id, verb_id: verb_id,
        context_id: owner.context_id, instance_id: owner.instance_id, requires: claims,
        gives: string_at(verb, "gives"), needs_port: owner.needs_port
    })
end fn

# Reuse the entire invocation plan, including module and verb requirements.
# Neither the declaration nor this plan carries permission to invoke it.
pub fn plan_card_settings(application: Value, module_id: text, context_id: text,
                          instance_id: text) -> Result<card_settings_plan, text>
    let planned = plan_module(application, module_id, context_id, instance_id)
    if planned.is_error() then return Result.Error(planned.unwrap_error()) end if
    let block = named(application, "modules", module_id)
    let panel = member(block, "settings")
    if not has(panel, "action") then return Result.Error("card settings unavailable") end if
    let action = checked_invocation(planned.unwrap(), block, string_at(panel, "action"))
    if action.is_error() then return Result.Error(action.unwrap_error()) end if
    return Result.Ok(card_settings_plan {
        title: string_at(panel, "title"), route: string_at(panel, "route"),
        package_version: string_at(application, "version"), action: action.unwrap()
    })
end fn

# The host supplies its current instance in this context (empty if absent)
# and a fresh candidate for starts. Only the host can authorize an alternate.
pub fn plan_card_launch(application: Value, module_id: text, context_id: text,
                        current_id: text, fresh_id: text, alternate: bool) -> Result<card_launch, text>
    let issue = check_package(application)
    if issue != "" then return Result.Error(issue) end if
    let block = named(application, "modules", module_id)
    if string_at(block, "kind") != "card" then return Result.Error("expected a card") end if
    if current_id != "" and not identifier(current_id) then return Result.Error("invalid live instance") end if
    let single = not bool_value(member(block, "repeatable")).unwrap_or(true)
    let mut disposition = "start"
    let mut chosen = fresh_id
    if current_id != "" then
        if single and not alternate then
            disposition = "focus"
            chosen = current_id
        else
            if current_id == fresh_id then return Result.Error("expected a fresh instance") end if
            if alternate then disposition = "alternate" end if
        end if
    end if
    let owner = checked_module(application, module_id, context_id, chosen)
    if owner.is_error() then return Result.Error(owner.unwrap_error()) end if
    return Result.Ok(card_launch { disposition: disposition, owner: owner.unwrap() })
end fn

# A structural check only. The host must authorize the operation separately.
pub fn matches_arguments(application: Value, module_id: text, verb_id: text, arguments: Value) -> bool
    if check_package(application) != "" or kind(arguments).unwrap_or("") != "object" then return false end if
    let verb = named(named(application, "modules", module_id), "verbs", verb_id)
    if string_at(verb, "id") == "" then return false end if
    let specs = member(verb, "takes")
    let count = size(specs).unwrap_or(0)
    if size(arguments).unwrap() != count then return false end if
    let mut i: i64 = 0
    while i < count
        let key = object_key(specs, i).unwrap().unwrap()
        let expected = string_at(member(specs, key), "type")
        let supplied = member(arguments, key)
        let actual = kind(supplied).unwrap_or("")
        if expected == "string" and text_value(supplied).is_error() then return false end if
        if expected == "number" and actual != "integer" and actual != "decimal" then return false end if
        if expected == "boolean" and actual != "boolean" then return false end if
        i = i + 1
    end while
    return true
end fn
