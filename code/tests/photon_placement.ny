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
    let strip = add_desk(empty_strip(), tab).unwrap()
    let (page, names) = new_page("Personal", "root")
    let field = lambda_layout { page: page, names: names }
    let snapshot = inspect_desk(strip, page.revision as i64, 0, [], [], []).unwrap()
    let target = reactor_target { desk: snapshot, cell_id: "root", free_cards: 1, free_profiles: 0, unavailable: [] }
    let placed = place_lambda(open_palette(shelf, target), "place.org.anomalous.photon.page",
        pack, target, field, "browser").unwrap()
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
