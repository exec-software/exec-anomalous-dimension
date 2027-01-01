# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.lambda

import nil.std.core
import nil.std.system
import anomalous.application
import nil.std.io
import nil.std.collections
import nil.std.text
import lambda.lattice.document
import lambda.lattice.operation
import lambda.host.manifest
import lambda.host.catalogue
import anomalous.bridges.lambda
import anomalous.bridges.placement
import anomalous.desk
import anomalous.reactor

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn card_type(layout: lambda_layout, card: i32) -> text
    let atom = edge(layout.page.card_first_atom, card)
    require(atom != none_index, "missing card atom")
    require(edge(layout.page.atom_next, atom) == none_index, "extra card atom")
    return text_of(layout.names, value_at(layout.page.atom_type, atom))
end fn

# Optional integration against the teams' own descriptors. No application
# code is imported, launched or granted access by this check.
fn check_consumers(monitor: text, next_app: text)
    let metrics = open_lambda(monitor).unwrap()
    let dashboard = lambda_view(monitor, "").unwrap()
    require(check(dashboard.page) and card_count(dashboard.page) == 2, "Monitor dashboard")
    let cpu = edge(dashboard.page.cell_first_card, 0)
    require(card_type(dashboard, cpu) == "org.anomalous.monitor.cpu", "Monitor CPU")
    require(card_type(dashboard, edge(dashboard.page.card_next, cpu)) == "org.anomalous.monitor.memory", "Monitor memory")
    require(vec_length(search(metrics.catalogue, metrics.names, "processor")) == 1, "Monitor search")
    for id in ["org.anomalous.monitor.cpu", "org.anomalous.monitor.memory"]
        let output = plan_port(metrics.declaration, id, "usage", "review", "card-1").unwrap()
        let owner = output.owner
        require(owner.module_id == id and owner.surface == "card", "Monitor card identity")
        require(owner.requires.len() == 1 and owner.requires[0] == "system.metrics.read", "Monitor grant request")
        require(output.direction == "out" and output.content_type == "application/vnd.anomalous.usage-permille.v1", "Monitor output type")
    end for

    let next_package = open_lambda(next_app).unwrap()
    let app = next_package.declaration
    require(module_count(next_package.manifest) == 4, "Next module count")
    require(vec_length(search(next_package.catalogue, next_package.names, "")) == 3, "Next headless settings")
    let desk = lambda_view(next_app, "").unwrap()
    let chat = lambda_view(next_app, "chat").unwrap()
    let focus = lambda_view(next_app, "focus").unwrap()
    require(check(desk.page) and card_count(desk.page) == 3, "Next desk")
    require(check(chat.page) and card_count(chat.page) == 2, "Next chat")
    require(check(focus.page) and card_count(focus.page) == 1, "Next focus")
    let transcript = "co.antimatter.next.transcript"
    let composer = "co.antimatter.next.composer"
    require(card_type(focus, edge(focus.page.cell_first_card, 0)) == transcript, "Next focus content")
    require(compatible_ports(app, transcript, "reply", app, composer, "prefill"), "Next prefill")
    require(plan_invocation(app, composer, "send", "default", "card-1").is_error(), "invented send")
    let choice = plan_invocation(app, "co.antimatter.next.settings", "select-interface", "a2e", "window-1").unwrap()
    require(choice.package_id == "co.antimatter.next" and choice.context_id == "a2e", "Next identity")
    require(choice.requires.len() == 1 and choice.requires[0] == "preferences.write", "Next preference request")
    println("Lambda verified Monitor and Antimatter Next packages, permissions and layouts")
end fn

fn drop_target(layout: lambda_layout) -> reactor_target
    let tab = desk_tab { id: "active", title: "Notes", package_id: "", application: "",
        view_id: "", action_id: "", action_title: "", personal: true }
    let strip = add_desk(empty_strip(), tab).unwrap()
    let desk = inspect_desk(strip, layout.page.revision as i64, 0, [], [], []).unwrap()
    return reactor_target { desk: desk, cell_id: "root", free_cards: 2, free_profiles: 0, unavailable: [] }
end fn

fn check_package_drop(source: text)
    let columns = lambda_view(source, "edit").unwrap()
    let desk = drop_target(columns)
    let shelf = open_catalogue()
    let app = reactor_package { package_id: "example.studio", package_version: "1.0.0",
        generation: "first", declaration: source }
    require(register_application(shelf, app).is_ok(), "register Studio")
    let menu = open_palette(shelf, desk)
    let placed = place_lambda_default(menu, app, desk, columns, "added").unwrap()
    require(check(placed.page) and card_count(placed.page) == 4 and card_count(columns.page) == 2 and
        card_type(placed, 2) == "example.studio.editor" and card_type(placed, 3) == "example.studio.preview",
        "package drop did not append the complete ordered layout")
    require(place_lambda_default(menu, app, desk, columns, "again").is_error(), "reused package drop")
    let prior = open_palette(shelf, desk)
    require(remove_application(shelf, app.package_id, app.generation), "withdraw Studio")
    app.generation = "second"
    let cleared = replace_first(source, "default is true", "default is false")
    app.declaration = replace_first(cleared, "title is \"Focus\"", "title is \"Focus\"\n      default is true")
    require(register_application(shelf, app).is_ok(), "register Focus edition")
    require(place_lambda_default(prior, app, desk, columns, "stale").is_error(), "stale menu placed a new default")
    let mismatched = open_palette(shelf, desk)
    require(place_lambda_default(mismatched, app, desk, columns, "wrong").is_error() and
        not close_palette(mismatched) and card_count(columns.page) == 2, "single-card view ignored tile arrangement")
    let card = place_lambda(open_palette(shelf, desk), "place.example.studio.editor", app, desk, columns, "card").unwrap()
    require(card_count(card.page) == 3, "tool lost independent placement")
    let stack = lambda_view(source, "focus").unwrap()
    let destination = drop_target(stack)
    let plan = resolve_default(open_palette(shelf, destination), app, destination).unwrap()
    require(plan.view_id == "focus" and plan.arrangement == "stack" and plan.modules.len() == 1,
        "lost single-card view identity")
    let result = place_lambda_default(open_palette(shelf, destination), app, destination, stack, "focus").unwrap()
    require(check(result.page) and card_count(result.page) == 2 and card_count(stack.page) == 1 and
        value_at(result.page.cell_arrangement, 0) == arrange_stack and card_type(result, 1) == "example.studio.editor",
        "single-card package drop did not retain the stack")
    let (page, names) = new_page("Notes", "root")
    let field = lambda_layout { page: page, names: names }
    let free = drop_target(field)
    require(place_lambda_default(open_palette(shelf, free), app, free, field, "free").is_error() and
        card_count(page) == 0, "package drop implicitly changed a field into a tile")
end fn

fn main() -> i32
    let keyboard = open_lambda(read_text("code/examples/card-settings.nildata").unwrap()).unwrap()
    require(vec_length(search(keyboard.catalogue, keyboard.names, "preferences")) == 1, "settings search")
    if arg_count() == 2 then
        check_consumers(read_text(arg(0)).unwrap(), read_text(arg(1)).unwrap())
    else
        if arg_count() != 0 then return 2 end if
    end if
    let source = read_text("code/examples/studio.nildata").unwrap()
    check_package_drop(source)
    let opened = open_lambda(source)
    if opened.is_error() then panic(opened.unwrap_error()) end if
    let pack = opened.unwrap()
    let held = pack.manifest
    require(is_sound(check_manifests(held, pack.names)), "invalid host manifest")
    require(package_count(held) == 1 and module_count(held) == 3, "wrong package shape")
    require(text_of(pack.names, value_at(held.package_id, 0)) == "example.studio", "package id")
    require(exposure_count(held) == 2 and vec_length(card_exposures(held)) == 2, "exposures")
    require(exposures_of(held, 2) == 0, "headless module gained a view")
    require(port_count(held) == 2 and ports_of(held, 0) == 1 and ports_of(held, 1) == 1, "ports")
    require(value_at(held.port_direction, 0) == port_provides, "draft direction")
    require(value_at(held.port_direction, 1) == port_accepts, "content direction")
    require(text_of(pack.names, value_at(held.port_content, 0)) == "text/plain", "draft type")
    require(text_of(pack.names, value_at(held.port_content, 1)) == "text/plain", "content type")
    require(vec_length(search(pack.catalogue, pack.names, "")) == 2, "Reactor count")
    let hits = search(pack.catalogue, pack.names, "PROOFREAD")
    require(vec_length(hits) == 1, "keyword search")
    let match_id = value_at(pack.catalogue.atom_id, value_at(hits, 0))
    require(text_of(pack.names, match_id) == "example.studio.preview", "keyword result")

    let other_default = replace_first(replace_first(source, "default is true", "default is false"),
        "id is \"focus\"", "id is \"focus\"\n      default is true")
    require(card_count(lambda_view(other_default, "").unwrap().page) == 1, "package drop ignored default")
    let edit = lambda_view(source, "edit").unwrap()
    require(check(edit.page) and card_count(edit.page) == 2, "edit layout")
    require(value_at(edit.page.cell_kind, 0) == kind_tile, "edit root")
    require(value_at(edit.page.cell_arrangement, 0) == arrange_columns, "edit arrangement")
    let first = edge(edit.page.cell_first_card, 0)
    let second = edge(edit.page.card_next, first)
    require(card_type(edit, first) == "example.studio.editor", "first card")
    require(card_type(edit, second) == "example.studio.preview", "second card")
    let focus = lambda_view(source, "focus").unwrap()
    require(check(focus.page) and card_count(focus.page) == 1, "focus layout")
    require(value_at(focus.page.cell_arrangement, 0) == arrange_stack, "focus arrangement")
    require(card_type(focus, edge(focus.page.cell_first_card, 0)) == "example.studio.editor", "focus card")
    require(lambda_view(source, "unknown").is_error(), "undeclared view")

    # The order belongs to the view, independently of package declaration order.
    let editor = "item is \"example.studio.editor\""
    let preview = "item is \"example.studio.preview\""
    let reversed = replace_first(replace_first(source, preview, editor), editor, preview)
    let flipped = lambda_view(reversed, "edit").unwrap()
    let left = edge(flipped.page.cell_first_card, 0)
    require(card_type(flipped, left) == "example.studio.preview", "reversed first card")
    require(card_type(flipped, edge(flipped.page.card_next, left)) == "example.studio.editor", "reversed second card")

    let export_id = "id is \"example.studio.export\""
    let with_kind = export_id + "\n      kind is "
    let bar = open_lambda(replace_first(source, export_id, with_kind + "\"bar\"")).unwrap()
    require(dock_actions_of(bar.manifest, 0) == 1, "missing dock action")
    let backdrop = open_lambda(replace_first(source, export_id, with_kind + "\"backdrop\"")).unwrap()
    require(value_at(backdrop.manifest.exposure_kind, 2) == exposes_backdrop, "missing backdrop")
    let changed = replace_first(source, export_id, with_kind + "\"buffer\"")
    let refused = open_lambda(changed)
    require(refused.is_error(), "silently accepted a buffer exposure")
    require(refused.unwrap_error() == "unsupported Lambda exposure: buffer", "wrong buffer refusal")
    println("Lambda verified Studio's manifest, Reactor search and both shipped layouts")
    return 0
end fn
