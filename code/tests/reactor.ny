# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.reactor

import nil.std.core
import nil.std.io
import nil.std.text
import anomalous.application
import anomalous.desk
import anomalous.reactor

const preset: text = "preset.example.studio"
const profile: text = "create.example.studio"
const focus: text = "view.example.studio:focus"
const editor: text = "example.studio.editor"
const preview: text = "example.studio.preview"

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn studio(source: text) -> reactor_package
    return reactor_package { package_id: "example.studio", package_version: "1.0.0",
        generation: "install-1", declaration: source }
end fn

fn shape(id: text, selected: bool) -> desk_shape
    return desk_shape { atom_id: id, card_id: "card-" + id, module_id: "lambda.time.clock",
        package_id: "lambda.time", title: "Clock", state: "ready", selected: selected, staged: false }
end fn

# A personal Workspace desk already holds two Time atoms. Studio is a
# third package. Neither the focused module nor the tab owns its commands.
fn target() -> reactor_target
    let tab = desk_tab { id: "workbench-3", title: "Notes", application: "Workspace",
        package_id: "lambda.workspace", view_id: "personal-3", personal: true,
        action_id: "reactor", action_title: "+ Atom" }
    let strip = add_desk(empty_strip(), tab).unwrap()
    let desk = inspect_desk(strip, 4, 0, [shape("first", true), shape("second", false)], [], []).unwrap()
    return reactor_target { desk: desk, cell_id: "root", free_cards: 2, free_profiles: 1, unavailable: [] }
end fn

fn enabled(palette: reactor_palette, id: text) -> bool
    for row in palette_commands(palette, "")
        if row.id == id then return row.enabled end if
    end for
    panic("missing command " + id)
    return false
end fn

fn refused(palette: reactor_palette, id: text, current: reactor_package, live: reactor_target)
    let alias = palette
    let result = resolve_placement(palette, id, current, live)
    require(result.is_error(), "expected refusal " + id)
    require(result.unwrap_error() != "", "missing refusal reason")
    require(palette_commands(alias, "").len() == 0 and not close_palette(alias), "refusal left a live palette")
end fn

fn check_commands(shelf: reactor_catalogue, app: reactor_package)
    let live = target()
    let palette = open_palette(shelf, live)
    let rows = palette_commands(palette, "")
    require(rows.len() == 5 and rows[0].id == profile and rows[1].id == preset, "Studio catalogue")
    let hits = palette_commands(palette, "PROOFREAD")
    require(hits.len() == 1 and hits[0].id == "place." + preview, "keyword search")
    let row = hits[0]
    row.enabled = false
    row.id = "place.example.studio.export"
    require(enabled(palette, "place." + preview), "query altered the host catalogue")
    let alias = palette
    let plan = resolve_placement(palette, preset, app, live).unwrap()
    require(plan.command_id == preset and plan.package_id == app.package_id and plan.package_version == "1.0.0"
        and plan.package_title == "Studio" and plan.desk_id == "workbench-3" and plan.cell_id == "root", "placement identity")
    require(not plan.new_profile and plan.view_id == "edit" and plan.arrangement == "columns"
        and plan.modules.len() == 2 and plan.modules[0] == editor and plan.modules[1] == preview, "ordered layout")
    require(live.desk.tab.package_id == "lambda.workspace" and live.desk.shapes.len() == 2
        and live.desk.wires.len() == 0 and live.desk.revision == 4, "plan changed the desk")
    refused(alias, preset, app, live)
    plan.modules[0] = "changed"
    let fresh = resolve_placement(open_palette(shelf, live), preset, app, live).unwrap()
    require(fresh.modules[0] == editor, "mutated plan altered the installed preset")
    let next = resolve_placement(open_palette(shelf, live), focus, app, live).unwrap()
    require(next.view_id == "focus" and next.arrangement == "stack" and next.modules.len() == 1
        and next.modules[0] == editor, "alternate view")
    let single = resolve_placement(open_palette(shelf, live), "place." + preview, app, live).unwrap()
    require(single.modules.len() == 1 and single.modules[0] == preview and not single.new_profile, "one card")
    for id in ["place.example.studio.export", "export-text", "clear", "draft", "view.example.studio:absent"]
        refused(open_palette(shelf, live), id, app, live)
    end for
    let cancelled = open_palette(shelf, live)
    require(close_palette(cancelled), "cancel")
    refused(cancelled, profile, app, live)
end fn

# A background close invalidates a menu even when the active desk,
# page and selection are unchanged. A fresh menu can still place the card.
fn check_removed_desk(shelf: reactor_catalogue, app: reactor_package)
    let live = target()
    let other = desk_tab { id: "other", title: "Other", application: "", package_id: "",
        view_id: "", personal: true, action_id: "", action_title: "" }
    let strip = add_desk(add_desk(empty_strip(), other).unwrap(), live.desk.tab).unwrap()
    let shapes = live.desk.shapes
    live.desk = inspect_desk(strip, 4, 0, shapes, [], []).unwrap()
    let palette = open_palette(shelf, live)
    let after = remove_desk(strip, "other").unwrap()
    live.desk = inspect_desk(after, 4, 0, shapes, [], []).unwrap()
    require(after.active == strip.active and after.generation == strip.generation + 1, "background close")
    refused(palette, preset, app, live)
    require(resolve_placement(open_palette(shelf, live), preset, app, live).is_ok(), "fresh menu after close")
end fn

fn check_limits(shelf: reactor_catalogue, app: reactor_package)
    let live = target()
    live.free_cards = 1
    live.free_profiles = 0
    let tight = open_palette(shelf, live)
    require(not enabled(tight, preset) and not enabled(tight, profile) and enabled(tight, focus), "capacity")
    live.free_cards = 2
    live.free_profiles = 1
    refused(tight, preset, app, live)
    live.unavailable.push(preview)
    let blocked = open_palette(shelf, live)
    require(not enabled(blocked, preset) and not enabled(blocked, "place." + preview)
        and enabled(blocked, focus) and enabled(blocked, profile), "unavailable placement")
    refused(blocked, preset, app, target())
    live.free_cards = 0
    let created = resolve_placement(open_palette(shelf, live), profile, app, live).unwrap()
    require(created.new_profile and created.modules.len() == 0 and created.package_id == app.package_id, "empty profile")
    live.free_profiles = 0
    refused(open_palette(shelf, target()), profile, app, live)
end fn

fn check_stale(shelf: reactor_catalogue, source: text)
    for change in ["tab", "owner", "switch-back", "page", "link", "selection", "cell", "capacity",
                   "availability", "selected-module", "selected-package", "package", "version", "edition", "declaration"]
        let live = target()
        let palette = open_palette(shelf, live)
        let app = studio(source)
        if change == "tab" then live.desk.tab.id = "workbench-4"
        else if change == "owner" then live.desk.tab.package_id = "lambda.time"
        else if change == "switch-back" then live.desk.generation = 3
        else if change == "page" then live.desk.revision = 5
        else if change == "link" then live.desk.link_revision = 1
        else if change == "selected-module" then
            let selected = live.desk.shapes[0]
            selected.module_id = "lambda.time.timer"
        else if change == "selected-package" then
            let selected = live.desk.shapes[0]
            selected.package_id = "lambda.other"
        else if change == "selection" then
            let first = live.desk.shapes[0]
            let second = live.desk.shapes[1]
            first.selected = false
            second.selected = true
        else if change == "cell" then live.cell_id = "other"
        else if change == "capacity" then live.free_cards = 1
        else if change == "availability" then live.unavailable.push(editor)
        else if change == "package" then app.package_id = "example.other"
        else if change == "version" then app.package_version = "2"
        else if change == "edition" then app.generation = "install-2"
        else if change == "declaration" then app.declaration = source + "\n"
        end if
        refused(palette, preset, app, live)
        require(resolve_placement(palette, preset, studio(source), target()).is_error(), "stale reuse " + change)
    end for
    for change in ["tab", "cell", "revision", "count", "selection"]
        let bad = target()
        if change == "tab" then bad.desk.tab.id = ""
        else if change == "cell" then bad.cell_id = " "
        else if change == "revision" then bad.desk.revision = -1
        else if change == "count" then bad.free_cards = -1
        else
            let second = bad.desk.shapes[1]
            second.selected = true
        end if
        let palette = open_palette(shelf, bad)
        require(palette_commands(palette, "").len() == 0, "invalid target " + change)
        refused(palette, preset, studio(source), target())
    end for
end fn

# A nested package can legitimately declare the same module IDs as its
# parent. A place.<module> command must never have two providers.
fn check_collision(source: text)
    let child = replace(source, "example.studio", "example.studio.child")
    let parent = replace_first(child, "example.studio.child", "example.studio")
    let other = studio(child)
    other.package_id = "example.studio.child"
    other.generation = "child-1"
    let shelf = open_catalogue()
    require(open_application(child).is_ok() and register_application(shelf, studio(parent)).is_ok(), "valid nested packages")
    require(register_application(shelf, other).is_error(), "two providers for one module")
end fn

fn main() -> i32
    let source = read_text("code/examples/studio.nildata").unwrap()
    check_collision(source)
    let shelf = open_catalogue()
    let version = studio(source)
    version.package_version = "2"
    require(register_application(shelf, version).is_error(), "unverified package version")
    let invalid = studio(source)
    invalid.generation = " "
    require(register_application(shelf, invalid).is_error(), "blank generation")
    let tools = reactor_package { package_id: "example.tools", package_version: "1", generation: "other",
        declaration: read_text("code/examples/tools.nildata").unwrap() }
    require(register_application(shelf, tools).is_error(), "headless package")
    let duplicate = replace_first(source, preview, editor)
    require(register_application(shelf, studio(duplicate)).is_error(), "duplicate module")
    let registration = studio(source)
    require(register_application(shelf, registration).unwrap() == 1, "initial registration")
    registration.declaration = ""
    let app = studio(source)
    let original = open_palette(shelf, target())
    require(register_application(shelf, app).is_error(), "duplicate package")
    require(not remove_application(shelf, app.package_id, "unknown"), "wrong generation")
    require(enabled(original, preset), "failed change invalidated catalogue")
    check_commands(shelf, app)
    check_limits(shelf, app)
    check_removed_desk(shelf, app)
    check_stale(shelf, source)
    require(remove_application(shelf, app.package_id, app.generation), "withdraw Studio")
    require(palette_commands(original, "").len() == 0, "stale catalogue after withdrawal")
    let replacement = studio(source)
    replacement.generation = "install-2"
    require(register_application(shelf, replacement).unwrap() == 3, "replace edition")
    refused(original, preset, replacement, target())
    require(resolve_placement(open_palette(shelf, target()), preset, replacement, target()).is_ok(), "fresh catalogue")
    let retained = open_palette(shelf, target())
    let alias = shelf
    require(close_catalogue(alias) and not close_catalogue(shelf), "close once across aliases")
    refused(retained, preset, replacement, target())
    require(register_application(shelf, app).is_error(), "closed catalogue accepted an application")
    require(palette_commands(open_palette(shelf, target()), "").len() == 0, "closed catalogue offered commands")
    println("Hosted Reactor catalogue checks passed")
    return 0
end fn
