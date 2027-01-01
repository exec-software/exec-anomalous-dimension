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

fn check_toolbox(shelf: reactor_catalogue, app: reactor_package)
    let live = target()
    let palette = open_palette(shelf, live)
    let mine = desk_tab { id: "workbench-4", title: "Printing proofs", package_id: app.package_id,
        application: "Studio", view_id: "edit", personal: true, action_id: "custom", action_title: "Mine" }
    let packaged = desk_tab { id: "original", title: "Shipped desk", package_id: app.package_id,
        application: "Studio", view_id: "focus", personal: false, action_id: "", action_title: "" }
    let tabs = [mine, live.desk.tab, packaged]
    let groups = palette_toolbox(palette, tabs, "")
    require(groups.len() == 1, "unregistered tabs created sections")
    let section = groups[0]
    require(section.package_id == app.package_id and section.title == "Studio" and
        section.create_profile.id == profile and section.default_view_id == "edit" and
        section.default_command_id == preset and section.default_enabled, "application header")
    require(section.shipped.len() == 2 and section.shipped[0].title == "Write and preview" and
        section.shipped[0].command_id == preset and section.shipped[1].command_id == focus and
        section.shipped[1].view_id == "focus", "shipped view identity")
    require(section.personal.len() == 1 and section.personal[0].desk_id == mine.id and
        section.personal[0].view_id == "edit", "personal link mixed with shipped names")
    require(section.tools.len() == 2 and section.tools[0].id == "place." + editor and
        section.tools[1].id == "place." + preview, "headless tool leaked")
    let notes = palette_toolbox(palette, tabs, "  PROOFS studio  ")[0]
    require(notes.personal.len() == 1 and notes.shipped.len() == 0 and notes.tools.len() == 0 and
        notes.default_command_id == preset, "personal search lost its application action")
    let views = palette_toolbox(palette, tabs, "writing")[0]
    require(views.shipped.len() == 1 and views.shipped[0].view_id == "edit", "shipped tag search")
    let cards = palette_toolbox(palette, tabs, "PROOFREAD")[0]
    require(cards.tools.len() == 1 and cards.tools[0].id == "place." + preview, "tool keyword search")
    require(palette_toolbox(palette, [], "Printing").len() == 0 and
        palette_toolbox(palette, tabs, "export-text").len() == 0, "hidden result")
    section.create_profile.enabled = false
    section.default_command_id = "place." + editor
    section.shipped[0].title = "Changed"
    section.tools[0].id = "other"
    section.personal[0].title = "Changed"
    let fresh = palette_toolbox(palette, tabs, "")[0]
    require(fresh.create_profile.enabled and fresh.tools[0].id == "place." + editor and
        fresh.shipped[0].title == "Write and preview" and mine.title == "Printing proofs", "aliased rows")
    let restored = resolve_default(palette, app, live).unwrap()
    require(restored.command_id == preset and restored.view_id == "edit" and restored.arrangement == "columns"
        and restored.modules.len() == 2 and restored.modules[1] == preview, "default from private edition")
    require(palette_toolbox(palette, tabs, "").len() == 0 and
        resolve_default(palette, app, live).is_error(), "consumed toolbox")
    refused(open_palette(shelf, live), mine.id, app, live)
    live.unavailable.push(preview)
    let blocked = open_palette(shelf, live)
    let limited = palette_toolbox(blocked, tabs, "")[0]
    require(not limited.default_enabled and not limited.shipped[0].enabled and limited.shipped[1].enabled and
        not limited.tools[1].enabled, "default bypassed unavailable tool")
    require(resolve_default(blocked, app, target()).is_error() and not close_palette(blocked), "disabled at open")
    require(resolve_default(open_palette(shelf, target()), app, live).is_error(), "unavailable at dispatch")
end fn

# Inspect the discriminated payload. Even a one-card default and its
# underlying atom must remain separate choices when their command IDs match.
fn item_tag(node: reactor_node) -> text
    match node.kind
        reactor_item.Group -> return "group"
        reactor_item.Application(drop) -> return if drop then "drop" else "browse" end if
        reactor_item.DefaultView(view) -> return "default " + view.view_id
        reactor_item.ShippedView(view) -> return "view " + view.view_id
        reactor_item.CustomView(link) -> return "custom " + link.desk_id
        reactor_item.CreateView(command) -> return "create " + command.id
        reactor_item.Atom(command) -> return "atom " + command.id
        reactor_item.Desk(link) -> return "desk " + link.desk_id
    end match
    return ""
end fn

fn check_tree(shelf: reactor_catalogue, app: reactor_package)
    let live = target()
    let mine = desk_tab { id: "edit/1", title: "Notes", package_id: app.package_id,
        application: "Studio", view_id: "edit", personal: true, action_id: "custom", action_title: "Mine" }
    let tabs = [mine, live.desk.tab]
    let menu = open_palette(shelf, live)
    let nodes = palette_tree(menu, tabs, true, "")
    let tags = ["group", "drop", "default edit", "group", "view focus", "group", "custom edit/1",
        "create " + profile, "group", "atom place." + editor, "atom place." + preview,
        "group", "desk edit/1", "desk workbench-3"]
    require(nodes.len() == tags.len(), "missing branch or duplicate default")
    let mut index: i64 = 0
    for node in nodes
        require(item_tag(node) == tags[index], "unexpected node type " + node.id)
        let mut parent = node.parent_id == ""
        let mut earlier: i64 = 0
        while earlier < index
            require(node.id != nodes[earlier].id, "duplicate node ID")
            if node.parent_id == nodes[earlier].id then parent = true end if
            earlier = earlier + 1
        end while
        require(parent and node.id != "", "tree lost its ancestor")
        index = index + 1
    end for
    require(nodes[0].id == "applications" and nodes[1].package_id == app.package_id and
        nodes[2].parent_id == nodes[1].id and nodes[4].parent_id == nodes[3].id and
        nodes[6].parent_id == nodes[5].id and nodes[7].parent_id == nodes[5].id and
        nodes[11].id == "desks" and nodes[12].title == nodes[13].title, "parent or same-title desk links")
    let filtered = palette_tree(menu, tabs, true, "  proofread Studio  ")
    require(filtered.len() == 4 and filtered[3].id == nodes[10].id and
        filtered[3].parent_id == filtered[2].id and item_tag(filtered[1]) == "drop", "filtered atom path")
    let desks = palette_tree(menu, [live.desk.tab, mine], true, "desks notes")
    require(desks.len() == 3 and desks[1].id == nodes[13].id and desks[2].id == nodes[12].id, "stable desk keys")
    require(palette_tree(menu, tabs, false, "desks notes").len() == 0 and
        palette_tree(menu, tabs, false, "custom").len() == 5 and
        palette_tree(menu, [], true, "default").len() == 3, "search groups or optional desks")
    match nodes[6].kind
        reactor_item.CustomView(link) -> link.title = "Forged"
        _ -> panic("missing personal link")
    end match
    match nodes[9].kind
        reactor_item.Atom(command) -> command.id = "Forged"
        _ -> panic("missing atom link")
    end match
    require(mine.title == "Notes" and item_tag(palette_tree(menu, [], false, "draft")[3]) == "atom place." + editor,
        "tree exposed a retained command or desk")
    refused(menu, nodes[2].id, app, live)
    require(palette_tree(menu, tabs, true, "").len() == 0, "spent menu still showed desks")
    live.free_cards = 1
    let limited = palette_tree(open_palette(shelf, live), tabs, false, "")
    require(item_tag(limited[1]) == "browse" and item_tag(limited[4]) == "view focus", "disabled disclosure")
    match limited[2].kind
        reactor_item.DefaultView(view) -> require(not view.enabled, "disabled default became a drop")
        _ -> panic("missing disabled default")
    end match
    let empty = open_catalogue()
    let standalone = open_palette(empty, live)
    require(palette_tree(standalone, tabs, true, "").len() == 3 and
        palette_tree(standalone, tabs, false, "").len() == 0, "desks depend on registered applications")
    close_catalogue(empty)
    require(palette_tree(standalone, tabs, true, "").len() == 0, "closed catalogue retained links")
end fn

fn check_defaults(source: text)
    let live = target()
    let shelf = open_catalogue()
    let fallback = replace_first(source, "default is true", "default is false")
    let app = studio(replace_first(fallback, "title is \"Focus\"", "title is \"Focus\"\n      default is true"))
    require(register_application(shelf, app).is_ok(), "one-card default")
    let cards = split(source, "  views is an array").get(0).unwrap() + "end object\n"
    let other = studio(replace(cards, "example.studio", "example.second"))
    other.package_id = "example.second"
    require(register_application(shelf, other).is_ok(), "tool-only package")
    let palette = open_palette(shelf, live)
    let groups = palette_toolbox(palette, [], "")
    require(groups.len() == 2 and groups[0].title == groups[1].title and
        groups[1].package_id == other.package_id, "same title merged two applications")
    require(groups[0].default_view_id == "focus" and groups[0].default_command_id == "place." + editor and
        groups[0].shipped.len() == 2 and groups[0].shipped[1].command_id == "view.example.studio:edit" and
        palette_commands(palette, "").len() == 7, "single card duplicated or selected first view")
    require(groups[1].shipped.len() == 0 and groups[1].default_command_id == "" and
        not groups[1].default_enabled and groups[1].tools.len() == 2, "invented a default view")
    require(palette_toolbox(palette, [], "example.second")[0].package_id == other.package_id, "package search")
    let apps = palette_tree(palette, [], false, "")
    let other_nodes = palette_tree(palette, [], false, other.package_id)
    require(item_tag(apps[1]) == "drop" and item_tag(apps[2]) == "default focus" and
        apps[1].title == other_nodes[1].title and apps[1].id != other_nodes[1].id and
        item_tag(other_nodes[1]) == "browse" and other_nodes.len() == 7, "same-title tool-only application")
    let plan = resolve_default(palette, app, live).unwrap()
    require(plan.view_id == "focus" and plan.arrangement == "stack" and plan.modules.len() == 1 and
        plan.modules[0] == editor and plan.command_id == "place." + editor, "lost single-card view")
    let tool = resolve_placement(open_palette(shelf, live), "place." + editor, app, live).unwrap()
    require(tool.view_id == "" and tool.arrangement == "", "tool unexpectedly restored a view")
    let empty = open_palette(shelf, live)
    require(resolve_default(empty, other, live).is_error() and not close_palette(empty), "no default reused menu")
    let stale = open_palette(shelf, live)
    require(remove_application(shelf, app.package_id, app.generation), "withdraw default")
    let next = studio(fallback)
    next.generation = "next"
    require(register_application(shelf, next).is_ok(), "fallback edition")
    require(palette_tree(stale, [live.desk.tab], true, "").len() == 0 and
        palette_toolbox(stale, [], "").len() == 0 and resolve_default(stale, next, live).is_error(),
        "old package drop selected replacement")
    let changed = open_palette(shelf, live)
    require(resolve_default(changed, app, live).is_error() and not close_palette(changed), "stale edition")
    let before = open_palette(shelf, live)
    live.desk.revision = live.desk.revision + 1
    require(resolve_default(before, next, live).is_error(), "stale desk")
    require(resolve_default(open_palette(shelf, live), next, live).unwrap().view_id == "edit", "first view fallback")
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
    check_toolbox(shelf, app)
    check_tree(shelf, app)
    check_defaults(source)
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
