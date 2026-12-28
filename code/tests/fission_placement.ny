# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.fission_placement

import nil.std.core
import nil.std.collections
import nil.std.io
import nil.std.system
import anomalous.bridges.lambda
import anomalous.bridges.placement
import anomalous.desk
import anomalous.reactor
import lambda.lattice.document
import lambda.lattice.operation

const overview: text = "preset.org.anomalous.fission"
const status: text = "org.anomalous.fission.status"
const lifecycle: text = "org.anomalous.fission.lifecycle"

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn destination(layout: lambda_layout, desk_id: text, capacity: i64) -> reactor_target
    let tab = desk_tab {
        id: desk_id, title: "Studio", package_id: "example.studio", application: "Studio",
        view_id: "edit", action_id: "", action_title: "", personal: true
    }
    let strip = add_desk(empty_strip(), tab).unwrap()
    let shapes: array<desk_shape> = []
    let mut i: i32 = 0
    while i < atom_count(layout.page)
        let card = edge(layout.page.atom_card, i)
        let key = text_of(layout.names, value_at(layout.page.atom_type, i))
        let package_id = if key == status or key == lifecycle then "org.anomalous.fission" else "example.studio" end if
        shapes.push(desk_shape {
            card_id: text_of(layout.names, value_at(layout.page.card_id, card)),
            atom_id: text_of(layout.names, value_at(layout.page.atom_id, i)),
            module_id: key, package_id: package_id, selected: i == 0, staged: false,
            title: text_of(layout.names, value_at(layout.page.card_title, card)), state: "ready"
        })
        i = i + 1
    end while
    let shot = inspect_desk(strip, layout.page.revision as i64, 0, shapes, [], []).unwrap()
    return reactor_target { desk: shot, cell_id: "root", free_cards: capacity, free_profiles: 1, unavailable: [] }
end fn

fn verify_card(layout: lambda_layout, card: i32, key: text, title: text, suffix: text)
    let page = layout.page
    let atom = edge(page.card_first_atom, card)
    require(atom != none_index and edge(page.atom_next, atom) == none_index, "one atom per card")
    require(text_of(layout.names, value_at(page.atom_type, atom)) == key, "wrong module")
    require(text_of(layout.names, value_at(page.card_title, card)) == title, "wrong card title")
    require(card_named(page, layout.names, "guest-card-" + suffix) == card, "wrong card ID")
    require(lambda.lattice.operation::atom_named(page, layout.names, "guest-atom-" + suffix) == atom, "wrong atom ID")
    require(card_holding(page, layout.names, "guest-molecule-" + suffix) == card, "wrong molecule ID")
end fn

fn rejected(palette: reactor_palette, id: text, pack: reactor_package, target: reactor_target,
            layout: lambda_layout, prefix: text)
    let cards = card_count(layout.page)
    let atoms = atom_count(layout.page)
    let revision = layout.page.revision
    let count = vec_length(layout.names)
    let result = place_lambda(palette, id, pack, target, layout, prefix)
    require(result.is_error() and result.unwrap_error() != "", "unexpected placement of " + id)
    require(not close_palette(palette), "failed command left its palette open")
    require(card_count(layout.page) == cards and atom_count(layout.page) == atoms and
            layout.page.revision == revision and vec_length(layout.names) == count and check(layout.page),
            "partial change after refusal")
end fn

fn main() -> i32
    if arg_count() != 1 then return 2 end if
    let pack = reactor_package {
        package_id: "org.anomalous.fission", package_version: "v1-rc.1",
        generation: "install-1", declaration: read_text(arg(0)).unwrap()
    }
    let catalogue = open_catalogue()
    require(register_application(catalogue, pack).is_ok(), "register Fission")
    let source = read_text("code/examples/studio.nildata").unwrap()
    let studio = lambda_view(source, "edit").unwrap()
    let desk = destination(studio, "workshop", 2)
    let palette = open_palette(catalogue, desk)
    let names = vec_length(studio.names)
    let revision = studio.page.revision
    let placed = place_lambda(palette, overview, pack, desk, studio, "guest")
    if placed.is_error() then panic(placed.unwrap_error()) end if
    let result = placed.unwrap()
    require(check(result.page) and card_count(result.page) == 4 and atom_count(result.page) == 4 and
            result.page.revision == revision + 4, "incomplete placement")
    require(card_count(studio.page) == 2 and studio.page.revision == revision and
            vec_length(studio.names) == names and handle_of(studio.names, "guest-card-0") == none_index,
            "original Studio page or name table changed")
    let editor = edge(result.page.cell_first_card, 0)
    let preview = edge(result.page.card_next, editor)
    let left = edge(result.page.card_next, preview)
    let right = edge(result.page.card_next, left)
    require(editor == 0 and preview == 1 and edge(result.page.card_next, right) == none_index,
            "original order changed or headless module exposed")
    verify_card(result, left, status, "Guest status", "0")
    verify_card(result, right, lifecycle, "Guest lifecycle", "1")
    rejected(palette, overview, pack, desk, studio, "repeat")
    rejected(open_palette(catalogue, desk), "place.org.anomalous.fission.host", pack, desk, studio, "hidden")
    rejected(open_palette(catalogue, desk), "create.org.anomalous.fission", pack, desk, studio, "profile")
    rejected(open_palette(catalogue, desk), overview, pack, desk, result, "stale")
    let missing = destination(studio, "workshop", 2)
    missing.cell_id = "absent"
    rejected(open_palette(catalogue, missing), overview, pack, missing, studio, "unknown")
    let compact = lambda_view(source, "focus").unwrap()
    let stack = destination(compact, "workshop", 2)
    rejected(open_palette(catalogue, stack), overview, pack, stack, compact, "would-rearrange")
    let moved = destination(studio, "workshop", 2)
    let shape = moved.desk.shapes[0]
    shape.module_id = "example.studio.preview"
    rejected(open_palette(catalogue, moved), overview, pack, moved, studio, "other-module")
    let limited = destination(studio, "workshop", 1)
    rejected(open_palette(catalogue, limited), overview, pack, desk, studio, "disabled")
    rejected(open_palette(catalogue, desk), overview, pack, limited, studio, "shrunk")
    let occupied = destination(result, "workshop", 2)
    rejected(open_palette(catalogue, occupied), overview, pack, occupied, result, "guest")

    # The final AddAtom reaches an existing ID after three successful edits
    # on the private candidate. Neither new card can reach the original.
    let (extra, grown) = apply(studio.page, Operation.AddAtom(AtomRequest {
        molecule: "example.studio.editor", atom_id: "partial-atom-1", atom_type: "example.studio.editor",
        index: none_index
    }), studio.names)
    require(extra.ok, "prepare late collision")
    let collision = lambda_layout { page: extra.page, names: grown }
    let live = destination(collision, "workshop", 2)
    let count = vec_length(collision.names)
    let failed = place_lambda(open_palette(catalogue, live), overview, pack, live, collision, "partial")
    require(failed.is_error() and failed.unwrap_error() == "atom name partial-atom-1 is taken",
            "expected failure on the final atom")
    require(check(collision.page) and card_count(collision.page) == 2 and atom_count(collision.page) == 3 and
            collision.page.revision == revision + 1 and vec_length(collision.names) == count and
            handle_of(collision.names, "partial-card-0") == none_index, "partial placement after collision")

    let alternate = destination(studio, "other", 2)
    rejected(open_palette(catalogue, desk), overview, pack, alternate, studio, "wrong")
    let single = place_lambda(open_palette(catalogue, alternate), "place." + status, pack, alternate, studio, "guest")
    require(single.is_ok() and card_count(single.unwrap().page) == 3, "independent placement in another context")
    verify_card(single.unwrap(), 2, status, "Guest status", "0")
    require(card_count(result.page) == 4, "cross-desk alias")
    println("Reactor placed Fission cards atomically in Studio and rejected stale or partial placements")
    return 0
end fn
