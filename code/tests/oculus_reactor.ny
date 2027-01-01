# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.oculus_reactor

import nil.std.core
import nil.std.io
import nil.std.text
import anomalous.desk
import anomalous.reactor
import lambda.host.metrics
import lambda.lattice.document
import lambda.surface.desktop
import oculus.lattice.cell
import oculus.lambda.uniscreen

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

# The committed Linux host has two built-in desks, room for four in
# total, and one root cell per workbench. Resolve the active desk afresh.
fn current_target(s: Uniscreen) -> reactor_target
    let desk = inspect_screen(s).unwrap()
    return reactor_target { desk: desk, cell_id: "root", free_cards: cell_capacity - desk.shapes.len(),
        free_profiles: 4 - s.books.len(), unavailable: [] }
end fn

fn check_commands(s: Uniscreen, catalogue: reactor_catalogue)
    let palette = open_palette(catalogue, current_target(s))
    let rows = palette_commands(palette, "")
    let mut count: i64 = 0
    for row in screen_commands(s)
        if starts_with(row.id, "create.org.anomalous.") or starts_with(row.id, "preset.org.anomalous.")
            or starts_with(row.id, "place.org.anomalous.") then
            require(count < rows.len() and row.id == rows[count].id, "Reactor command order " + row.id)
            require(row.enabled == rows[count].enabled, "Reactor availability " + row.id)
            count = count + 1
        end if
    end for
    require(count == 6 and count == rows.len(), "Monitor and Signal command sets")
    require(close_palette(palette), "close catalogue view")
end fn

fn run(s: Uniscreen, catalogue: reactor_catalogue, edition: reactor_package, id: text) -> placement_plan
    let palette = open_palette(catalogue, current_target(s))
    let live = current_target(s)
    let plan = resolve_placement(palette, id, edition, live).unwrap()
    require(plan.desk_id == live.desk.tab.id and plan.cell_id == "root" and plan.command_id == id
        and plan.package_id == edition.package_id, "placement identity")
    perform_command(s, plan.command_id)
    require(not metrics_allowed(s.metrics) and inspect_screen(s).unwrap().wires.len() == 0, "placement granted access")
    return plan
end fn

fn create(s: Uniscreen, catalogue: reactor_catalogue, edition: reactor_package)
    let count = s.books.len()
    let plan = run(s, catalogue, edition, "create." + edition.package_id)
    let desk = inspect_screen(s).unwrap()
    require(plan.new_profile and plan.modules.len() == 0 and s.books.len() == count + 1
        and s.panel == "rename" and desk.tab.personal and desk.tab.package_id == plan.package_id
        and desk.tab.application == plan.package_title and desk.tab.id != plan.desk_id
        and desk.shapes.len() == 0, "independent empty profile")
    screen_key(s, 27, false)
end fn

fn check_capacity(s: Uniscreen, catalogue: reactor_catalogue, monitor: reactor_package)
    # Fill a desk with real Lambda cards, reserving only one free slot.
    let book = current_book(s)
    let mut i: i64 = 0
    while i < cell_capacity - 1
        let (next, names) = desktop_input(book.desk, book.names, desk_stats, 0, 0)
        book.desk = next
        book.names = names
        i = i + 1
    end while
    let before = current_target(s)
    require(before.free_cards == 1 and before.free_profiles == 0, "final card slot and no desk slots")
    check_commands(s, catalogue)
    for id in ["create.org.anomalous.monitor", "preset.org.anomalous.monitor"]
        let palette = open_palette(catalogue, current_target(s))
        require(resolve_placement(palette, id, monitor, current_target(s)).is_error(), "over-capacity plan")
        perform_command(s, id)
        let after = current_target(s)
        require(after.desk.revision == before.desk.revision and after.desk.generation == before.desk.generation
            and after.free_cards == 1 and after.free_profiles == 0, "partial placement")
    end for
    let cpu = run(s, catalogue, monitor, "place.org.anomalous.monitor.cpu")
    let full = current_target(s)
    require(full.free_cards == 0 and cpu.modules.len() == 1
        and full.desk.shapes[cell_capacity - 1].module_id == cpu.modules[0], "last free slot")
    check_commands(s, catalogue)
end fn

fn main() -> i32
    let monitor = reactor_package { package_id: "org.anomalous.monitor", package_version: "1.0.0",
        generation: "monitor-1", declaration: read_text("../lambda/packages/monitor/application.nildata").unwrap() }
    let signal = reactor_package { package_id: "org.anomalous.signal", package_version: "1.0.0",
        generation: "signal-1", declaration: read_text("../lambda/packages/signal/application.nildata").unwrap() }
    let catalogue = open_catalogue()
    require(register_application(catalogue, monitor).is_ok() and register_application(catalogue, signal).is_ok(),
            "installed declarations")
    let s = new_screen()
    install_packages(s, true, true, true)
    check_commands(s, catalogue)
    let prior = open_palette(catalogue, current_target(s))
    create(s, catalogue, signal)
    let active = current_target(s)
    let menu = open_palette(catalogue, active)
    let sections = palette_toolbox(menu, [active.desk.tab], "")
    require(sections.len() == 2 and sections[0].package_id == monitor.package_id and
        sections[0].default_command_id == "preset.org.anomalous.monitor" and sections[0].tools.len() == 2 and
        sections[1].package_id == signal.package_id and sections[1].personal.len() == 1 and
        sections[1].personal[0].desk_id == active.desk.tab.id, "real toolbox and active Signal profile")
    let signal_default = resolve_default(menu, signal, active).unwrap()
    require(signal_default.view_id == "overview" and signal_default.arrangement == "stack" and
        signal_default.command_id == "place.org.anomalous.signal.peak", "Signal package drop lost its view")
    let id = "preset.org.anomalous.monitor"
    require(resolve_placement(prior, id, monitor, current_target(s)).is_error(), "old desk target")
    let layout = run(s, catalogue, monitor, id)
    let placed = inspect_screen(s).unwrap()
    require(not layout.new_profile and layout.view_id == "overview" and layout.arrangement == "columns"
        and layout.modules.len() == 2 and placed.shapes.len() == 2, "complete Monitor layout")
    require(placed.tab.package_id == signal.package_id and placed.shapes[0].module_id == layout.modules[0]
        and placed.shapes[1].module_id == layout.modules[1] and placed.shapes[0].state == "locked"
        and placed.shapes[1].state == "locked", "cross-package placement and order")
    let page = current_book(s).desk.page
    require(value_at(page.card_x, 0) + value_at(page.card_width, 0) <= value_at(page.card_x, 1)
        and value_at(page.card_y, 0) == value_at(page.card_y, 1), "Monitor columns")
    screen_chord(s, 122, 2)
    let undone = inspect_screen(s).unwrap()
    require(undone.shapes.len() == 0 and undone.tab.id == placed.tab.id, "undo the layout in one edit")
    screen_chord(s, 122, 3)
    let peak = run(s, catalogue, signal, "place.org.anomalous.signal.peak")
    let combined = inspect_screen(s).unwrap()
    require(peak.modules.len() == 1 and combined.shapes.len() == 3
        and combined.shapes[2].module_id == peak.modules[0] and combined.shapes[2].state == "unconnected",
        "redo and place a separate input")
    create(s, catalogue, monitor)
    check_capacity(s, catalogue, monitor)
    require(close_catalogue(catalogue), "retire host catalogue")
    println("Oculus and Dimension Reactor checks passed")
    return 0
end fn
