# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.photon_placement

import nil.std.core
import nil.std.io
import nil.std.system
import anomalous.bridges.lambda
import anomalous.bridges.placement
import anomalous.desk
import anomalous.reactor
import lambda.lattice.document
import lambda.lattice.operation

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn field_target(strip: desk_strip, revision: i64) -> reactor_target
    let snapshot = inspect_desk(strip, revision, 0, [], [], []).unwrap()
    return reactor_target { desk: snapshot, cell_id: "root", free_cards: 1, free_profiles: 0, unavailable: [] }
end fn

fn main() -> i32
    if arg_count() != 1 then return 2 end if
    let source = read_text(arg(0)).unwrap()
    let shipped = lambda_view(source, "").unwrap().page
    require(check(shipped) and card_count(shipped) == 1 and
        value_at(shipped.cell_kind, 0) == kind_tile and value_at(shipped.cell_arrangement, 0) == arrange_stack,
        "expected Photon's shipped one-card stack")

    # A personal field already exists. The package supplies only a card.
    let pack = reactor_package { package_id: "org.anomalous.photon", package_version: "v1-rc.1",
        generation: "install-1", declaration: source }
    let shelf = open_catalogue()
    require(register_application(shelf, pack).is_ok(), "register Photon")
    let tab = desk_tab { id: "personal", title: "Personal", application: "", package_id: "",
        view_id: "", personal: true, action_id: "", action_title: "" }
    let browser = desk_tab { id: "browser", title: "Work", application: "Photon", package_id: pack.package_id,
        view_id: "browse", personal: false, action_id: "reload", action_title: "Reload" }
    let notes = desk_tab { id: "notes", title: "Work", application: "", package_id: "",
        view_id: "", personal: true, action_id: "", action_title: "" }
    let pair = add_desk(add_desk(empty_strip(), browser).unwrap(), notes).unwrap()
    let strip = add_desk(pair, tab).unwrap()
    let (page, names) = new_page("Personal", "root")
    let field = lambda_layout { page: page, names: names }
    let revision = page.revision as i64
    let command = "place.org.anomalous.photon.page"
    let stale = open_palette(shelf, field_target(strip, revision))

    # Moving a background tab retires the menu even though its destination stays selected.
    let moved = move_desk(strip, "browser", 2).unwrap()
    require(moved.active == "personal" and moved.generation == strip.generation + 1 and
        moved.tabs[0].id == "notes" and moved.tabs[1].id == "personal" and moved.tabs[2].id == "browser",
        "drop did not use the final position")
    let row = moved.tabs[2]
    require(row.package_id == pack.package_id and row.application == "Photon" and row.view_id == "browse" and
        row.title == "Work" and not row.personal and row.action_id == "reload" and row.action_title == "Reload",
        "drag lost Photon tab metadata")
    require(place_lambda(stale, command, pack, field_target(moved, revision), field, "old").is_error(),
        "pre-drag placement survived a reorder")
    let left = move_desk(moved, "personal", 0).unwrap()
    require(left.active == "personal" and left.generation == moved.generation + 1 and
        left.tabs[0].id == "personal" and left.tabs[1].id == "notes" and left.tabs[2].id == "browser",
        "dragging the selected desk changed its identity")
    moved.tabs[2].action_title = "Edited"
    require(strip.tabs[0].action_title == "Reload" and left.tabs[2].action_title == "Reload",
        "moving aliased an earlier or later frame")
    require(move_desk(left, "missing", 0).is_error() and move_desk(left, "personal", -1).is_error() and
        move_desk(left, "personal", left.tabs.len()).is_error(), "invalid drop accepted")
    let last = desk_strip { tabs: left.tabs, active: left.active, generation: 9223372036854775807 }
    require(move_desk(last, "personal", 1).is_error(), "drag wrapped the generation")

    # A drop back on the same slot keeps the new menu usable.
    let palette = open_palette(shelf, field_target(left, revision))
    let same = move_desk(left, "personal", 0).unwrap()
    same.tabs[1].title = "Edited"
    require(same.generation == left.generation and same.active == "personal" and left.tabs[1].title == "Work",
        "same-slot drop changed the prior frame")
    let placed = place_lambda(palette, command, pack, field_target(same, revision), field, "browser").unwrap()
    let result = placed.page
    require(check(result) and value_at(result.cell_kind, 0) == kind_field and
        card_count(result) == 1 and atom_count(result) == 1, "page did not stay in a field")
    require(text_of(placed.names, value_at(result.atom_type, 0)) == "org.anomalous.photon.page", "wrong atom")
    require(value_at(result.card_width, 0) > 0 and value_at(result.card_height, 0) > 0 and
        value_at(result.card_z, 0) > 0, "missing field geometry")
    require(card_count(page) == 0 and value_at(shipped.cell_kind, 0) == kind_tile, "input changed")
    require(close_catalogue(shelf), "catalogue close")
    println("Photon kept its shipped stack and placed a page on a personal Lambda field")
    return 0
end fn
