# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.desk

import nil.std.core
import anomalous.desk

fn check(ok: bool, label: text)
    if not ok then panic("Desk check failed for " + label) end if
end fn

fn blank(id: text, title: text) -> desk_tab
    return desk_tab {
        id: id, title: title, package_id: "", application: "", view_id: "",
        action_id: "", action_title: "", personal: true
    }
end fn

fn editor() -> desk_tab
    return desk_tab {
        id: "studio", title: "Studio", package_id: "sample.paint", application: "Paint",
        view_id: "drawing", action_id: "inspect", action_title: "Inspect layers", personal: false
    }
end fn

fn test_move(pair: desk_strip)
    let strip = add_desk(pair, blank("notes", "Notes")).unwrap()
    let moved = move_desk(strip, "home", 2).unwrap()
    check(moved.tabs.len() == 3 and moved.tabs[0].id == "studio" and moved.tabs[1].id == "notes"
          and moved.tabs[2].id == "home", "drop at the final index")
    check(moved.active == "notes" and moved.generation == 4, "move background desk once")
    let left = move_desk(moved, "notes", 0).unwrap()
    check(left.active == "notes" and left.generation == 5 and left.tabs[0].id == "notes"
          and left.tabs[1].id == "studio" and left.tabs[2].id == "home", "move active desk left")
    let same = move_desk(left, "studio", 1).unwrap()
    check(same.generation == 5 and same.active == "notes", "drop in place")
    same.tabs[0].title = "Edited retained tab"
    same.tabs[1].action_title = "Edited dragged tab"
    moved.tabs[2].title = "Changed"
    check(left.tabs[0].title == "Notes" and left.tabs[1].action_title == "Inspect layers" and
          left.tabs[2].title == "Studio" and strip.tabs[0].title == "Studio", "every move detaches all tabs")
    check(move_desk(strip, "missing", 0).is_error() and move_desk(strip, "", 1).is_error() and
          move_desk(empty_strip(), "home", 0).is_error(), "known ID required")
    check(move_desk(strip, "home", -1).is_error() and move_desk(strip, "home", 3).is_error(),
          "outside final slots")
    let duplicate = desk_strip { tabs: [editor(), editor()], active: "studio", generation: 2 }
    check(move_desk(duplicate, "studio", 0).is_error(), "ambiguous drop")
    let invalid = desk_strip { tabs: strip.tabs, active: "gone", generation: 3 }
    check(move_desk(invalid, "home", 2).is_error(), "move with stale selection")
    let negative = desk_strip { tabs: strip.tabs, active: "notes", generation: -1 }
    check(move_desk(negative, "home", 0).is_error(), "invalid counter even on a no-op")
    let last = desk_strip { tabs: strip.tabs, active: "notes", generation: 9223372036854775807 }
    check(move_desk(last, "notes", 0).is_error() and
          move_desk(last, "notes", 2).unwrap().generation == last.generation, "only changes need headroom")
    check(strip.tabs[0].id == "home" and strip.tabs[2].id == "notes" and strip.generation == 3,
          "earlier frame remains current for its owner")
end fn

fn test_removal(pair: desk_strip)
    let three = add_desk(pair, blank("notes", "Notes")).unwrap()
    let middle = select_desk(three, "studio").unwrap()
    check(remove_desk(empty_strip(), "home").is_error(), "remove from empty strip")
    check(remove_desk(middle, "").is_error() and remove_desk(middle, "missing").is_error(),
          "remove needs a known ID")
    let duplicate = desk_strip { tabs: [editor(), editor()], active: "studio", generation: 2 }
    check(remove_desk(duplicate, "studio").is_error(), "ambiguous removal")
    let broken = desk_strip { tabs: [editor(), blank(" ", "Notes")], active: "studio", generation: 2 }
    check(remove_desk(broken, "studio").is_error(), "blank successor")
    let stale = desk_strip { tabs: middle.tabs, active: "gone", generation: middle.generation }
    check(remove_desk(stale, "notes").is_error(), "unknown active desk")
    let invalid = desk_strip { tabs: middle.tabs, active: "studio", generation: -1 }
    check(remove_desk(invalid, "home").is_error(), "remove with negative generation")

    let earlier = remove_desk(middle, "home").unwrap()
    let later = remove_desk(middle, "notes").unwrap()
    check(earlier.active == "studio" and later.active == "studio" and
          earlier.generation == 5 and later.generation == 5, "background close preserves selection")
    check(earlier.tabs.len() == 2 and earlier.tabs[0].id == "studio" and earlier.tabs[1].id == "notes"
          and active_desk(earlier).unwrap().action_id == "inspect", "retained order and binding")
    earlier.tabs[0].action_title = "Changed after removal"
    check(middle.tabs.len() == 3 and middle.generation == 4 and middle.active == "studio"
          and middle.tabs[1].action_title == "Inspect layers" and later.tabs[1].action_title == "Inspect layers",
          "removal detaches retained tabs and preserves earlier frames")

    let right = remove_desk(middle, "studio").unwrap()
    check(right.generation == 5 and right.active == "notes" and right.tabs.len() == 2 and
          right.tabs[0].id == "home" and right.tabs[1].id == "notes", "active close prefers right neighbor")
    check(remove_desk(right, "studio").is_error(), "repeat close")
    let left = remove_desk(right, "notes").unwrap()
    check(left.generation == 6 and left.active == "home" and left.tabs.len() == 1, "last position selects left")
    let closed = remove_desk(left, "home").unwrap()
    check(closed.generation == 7 and closed.tabs.len() == 0 and closed.active == "" and
          active_desk(closed).is_error(), "final removal retains generation")
    let reopened = add_desk(closed, blank("home", "Studio")).unwrap()
    check(reopened.generation == 8 and reopened.active == "home", "new desk after empty strip")
end fn

fn test_edge(edge: text, upper: bool, lower: bool)
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: -1 }).is_error(), edge + " before start")
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: 0 }).unwrap() == upper, edge + " start")
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: 499 }).unwrap() == upper, edge + " before half")
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: 500 }).unwrap() == lower, edge + " half")
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: 501 }).unwrap() == lower, edge + " after half")
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: 1000 }).unwrap() == lower, edge + " end")
    check(drawer_in_unibar(drawer_setting { edge: edge, anchor: 1001 }).is_error(), edge + " past end")
end fn

fn test_unibar(strip: desk_strip, selected: desk_strip)
    let upper = drawer_setting { edge: "left", anchor: 499 }
    let lower = drawer_setting { edge: "right", anchor: 500 }
    let frame = describe_unibar(strip, upper, "desktop").unwrap()
    check(frame.tab.id == "studio" and frame.tab.action_id == "inspect"
          and frame.generation == strip.generation and frame.layer == "desktop"
          and frame.drawer_in_menu, "active UNIBAR snapshot")
    let wiring = describe_unibar(selected, lower, "wiring").unwrap()
    check(wiring.tab.id == "home" and wiring.tab.action_id == ""
          and wiring.generation == selected.generation and wiring.layer == "wiring"
          and not wiring.drawer_in_menu, "blank desk wiring snapshot")
    let mut detached = frame.tab
    detached.action_title = "Edited copy"
    check(strip.tabs[1].action_title == "Inspect layers", "UNIBAR tab is detached")
    check(describe_unibar(empty_strip(), upper, "desktop").is_error(), "no UNIBAR without a desk")
    check(describe_unibar(strip, drawer_setting { edge: "side", anchor: 0 }, "wiring").is_error(),
          "UNIBAR rejects unknown drawer edge")
    check(describe_unibar(strip, drawer_setting { edge: "top", anchor: 1001 }, "desktop").is_error(),
          "UNIBAR rejects invalid drawer anchor")
    for layer in ["", "Desktop", "wiring ", "other"]
        check(describe_unibar(strip, upper, layer).is_error(), "UNIBAR rejects invalid layer")
    end for
end fn

fn sample_shape(atom: text) -> desk_shape
    return desk_shape { card_id: "panel", atom_id: atom, module_id: "tools." + atom,
        package_id: "tools", title: "Meter", state: "ready", selected: true, staged: false }
end fn

fn sample_port(atom: text, direction: text) -> shape_port
    return shape_port { atom_id: atom, port_id: "usage", direction: direction, content_type: "usage.v1" }
end fn

fn sample_link(source: text, target: text, connected: bool) -> desk_wire
    return desk_wire { source_atom: source, source_port: "usage",
        target_atom: target, target_port: "usage", connected: connected }
end fn

fn test_inspection(strip: desk_strip)
    let shapes: array<desk_shape> = []
    let ports: array<shape_port> = []
    let wires: array<desk_wire> = []
    check(inspect_desk(empty_strip(), 0, 0, shapes, ports, wires).is_error(), "no active desk")
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_ok(), "empty active desk")
    check(inspect_desk(strip, -1, 0, shapes, ports, wires).is_error(), "negative revision")
    check(inspect_desk(strip, 0, -1, shapes, ports, wires).is_error(), "negative link revision")
    let stale = desk_strip { tabs: strip.tabs, active: strip.active, generation: -1 }
    check(inspect_desk(stale, 0, 0, shapes, ports, wires).is_error(), "negative generation")

    let producer = sample_shape("cpu")
    shapes.push(producer)
    shapes.push(sample_shape("peak"))
    shapes.push(sample_shape("mean"))
    shapes.push(sample_shape("memory"))
    let output = sample_port("cpu", "out")
    ports.push(output)
    ports.push(sample_port("peak", "in"))
    ports.push(sample_port("mean", "in"))
    ports.push(sample_port("memory", "out"))
    let first = sample_link("cpu", "peak", true)
    wires.push(first)
    wires.push(sample_link("cpu", "mean", false))
    let snapshot = inspect_desk(strip, 7, 2, shapes, ports, wires).unwrap()
    check(snapshot.generation == strip.generation and snapshot.tab.id == strip.active
        and snapshot.revision == 7 and snapshot.link_revision == 2, "desk identity and revisions")
    check(snapshot.shapes[0].card_id == snapshot.shapes[1].card_id and snapshot.wires[0].connected
        and not snapshot.wires[1].connected, "multiple atoms on a card and shared source")
    let copy = inspect_shape(snapshot, "cpu").unwrap()
    copy.title = "Edited"
    snapshot.tab.title = "Copy"
    check(inspect_shape(snapshot, "cpu").unwrap().title == "Meter"
        and active_desk(strip).unwrap().title == "Studio", "detached tab and lookup")
    check(inspect_shape(snapshot, "absent").is_error(), "unknown atom")

    producer.state = " "
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "blank display state")
    producer.state = "idle"
    producer.card_id = ""
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "missing card identity")
    producer.card_id = "panel"
    producer.atom_id = "peak"
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "duplicate atom")
    producer.atom_id = "cpu"
    output.direction = "in"
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "reversed direction")
    output.direction = "out"
    output.content_type = "usage.v2"
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "different named types")
    output.content_type = "usage.v1"
    first.target_port = "missing"
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "unknown endpoint")
    first.target_port = "usage"
    wires.push(sample_link("memory", "mean", true))
    check(inspect_desk(strip, 0, 0, shapes, ports, wires).is_error(), "pending input already claimed")
    let no_links: array<desk_wire> = []
    output.atom_id = "ghost"
    check(inspect_desk(strip, 0, 0, shapes, ports, no_links).is_error(), "orphan port")
    output.atom_id = "cpu"
    ports.push(sample_port("cpu", "in"))
    check(inspect_desk(strip, 0, 0, shapes, ports, no_links).is_error(), "duplicate port identity")
    shapes.push(sample_shape("extra"))
    output.direction = "in"
    first.connected = false
    check(snapshot.shapes.len() == 4 and snapshot.ports.len() == 4 and snapshot.wires.len() == 2
        and snapshot.shapes[0].state == "ready" and snapshot.ports[0].direction == "out"
        and snapshot.wires[0].connected, "detached arrays and rows")
end fn

fn entry(id: text, title: text, key: i64) -> desk_command
    return desk_command { id: id, title: title, group: "Desktop", keywords: "",
        enabled: true, key: key, mods: 0 }
end fn

fn remap(id: text, key: i64, mods: i64) -> desk_binding
    return desk_binding { id: id, key: key, mods: mods }
end fn

fn test_commands()
    let drawer = entry("drawer", "Show drawer", 100)
    drawer.keywords = "panel quick"
    let desk = entry("desk", "New desk", 110)
    desk.enabled = false
    let settings = entry("settings", "Settings", 115)
    let commands = [drawer, desk, settings, entry("view", "Settings view", 0), entry("open", "Open settings", 0)]
    let none: array<desk_binding> = []
    let bound = bind_commands(commands, [remap("drawer", 115, 0), remap("settings", 100, 0)]).unwrap()
    check(command_for(bound, 100, 0) == "settings" and command_for(bound, 115, 0) == "drawer", "atomic swap")
    check(command_for(bound, 0, 0) == "" and command_for(bound, 110, 0) == ""
        and command_for(bound, 100, 1) == "", "unbound, disabled and wrong modifiers")
    bound[1].title = "Changed"
    check(desk.title == "New desk" and drawer.key == 100 and settings.key == 115, "detached bindings")
    let cleared = bind_commands(commands, [remap("drawer", 0, 0), remap("settings", 100, 1)]).unwrap()
    check(command_for(cleared, 100, 0) == "" and command_for(cleared, 100, 1) == "settings", "unbind and Shift")
    let clash = bind_commands(commands, [remap("drawer", 110, 0)])
    check(clash.is_error() and clash.unwrap_error() == "N is assigned to New desk", "disabled shortcut stays taken")
    check(bind_commands(commands, [remap("drawer", 97, 0), remap("ghost", 98, 0)]).is_error()
        and drawer.key == 100, "unknown override leaves defaults intact")
    check(bind_commands(commands, [remap("drawer", 97, 0), remap("drawer", 98, 0)]).is_error(), "repeated override")
    check(bind_commands([drawer, entry("drawer", "Other", 99)], none).is_error(), "duplicate command")
    check(bind_commands([drawer, entry("other", "Other", 100)], none).is_error(), "duplicate shortcut")
    check(bind_commands([entry(" ", "Other", 99)], none).is_error(), "missing command ID")
    check(bind_commands([entry("other", "", 99)], none).is_error(), "missing command title")
    for rejected in [remap("drawer", 0, 1), remap("drawer", 47, 0), remap("drawer", 112, 3),
                     remap("drawer", 65, 0), remap("drawer", 9, 0), remap("drawer", 42, 0),
                     remap("drawer", 97, -1), remap("drawer", 97, 16), remap("drawer", 97, 6),
                     remap("drawer", 97, 15)]
        check(bind_commands(commands, [rejected]).is_error(), "invalid or reserved override")
    end for
    check(shortcut_label(0, 0) == "" and shortcut_label(97, 6) == ""
        and shortcut_label(112, 3) == "Ctrl+Shift+P" and shortcut_label(96, 8) == "Meta+`"
        and shortcut_label(47, 1) == "Shift+/" and shortcut_label(57, 4) == "Alt+9", "shortcut labels")

    let found = search_commands([commands[4], commands[3], desk, settings, drawer], " SeTTings ")
    check(found.len() == 3 and found[0].id == "settings" and found[1].id == "view"
        and found[2].id == "open", "rank exact and prefix before substring")
    found[0].enabled = false
    check(settings.enabled, "detached search result")
    let mixed = search_commands(commands, "QUICK\tDesk  dra")
    check(mixed.len() == 1 and mixed[0].id == "drawer", "words across group, title and keywords")
    let all = search_commands(commands, "  \n")
    check(all.len() == 5 and all[0].id == "drawer" and not all[1].enabled and all[4].id == "open",
        "blank query retains order and disabled rows")
    check(search_commands(commands, "drawer missing").len() == 0, "all words required")
end fn

fn main() -> i64
    let empty = empty_strip()
    check(empty.generation == 0 and empty.active == "" and empty.tabs.len() == 0, "initial state")
    check(active_desk(empty).is_error(), "empty selection")
    check(select_desk(empty, "").is_error(), "no blank ID")
    check(add_desk(empty, blank(" \t", "Desk")).is_error(), "blank ID")
    check(add_desk(empty, blank("home", "\n ")).is_error(), "blank label")

    let home = add_desk(empty, blank("home", "Studio")).unwrap()
    check(empty.tabs.len() == 0 and home.generation == 1 and home.active == "home", "first desk")
    let personal = active_desk(home).unwrap()
    check(personal.personal and personal.application == "" and personal.action_id == "", "blank UNIBAR")
    check(add_desk(home, blank("home", "Other")).is_error(), "duplicate ID")
    check(select_desk(home, "absent").is_error(), "unknown selection")
    check(rename_desk(home, "absent", "Elsewhere").is_error(), "unknown rename")
    check(rename_desk(home, "home", "\t ").is_error(), "blank rename")
    check(select_desk(home, "home").unwrap().generation == 1, "repeat selection")
    check(rename_desk(home, "home", "Studio").unwrap().generation == 1, "repeat title")

    let mut incoming = editor()
    let pair = add_desk(home, incoming).unwrap()
    incoming.action_title = "Changed after add"
    check(home.tabs.len() == 1 and pair.tabs.len() == 2 and pair.generation == 2, "independent frames")
    check(pair.active == "studio" and pair.tabs[0].id == "home", "equal labels and stable order")
    let mut action = active_desk(pair).unwrap()
    check(action.application == "Paint" and action.action_id == "inspect" and
          action.action_title == "Inspect layers" and not action.personal, "active application and action")
    action.title = "Changed after read"
    check(pair.tabs[1].title == "Studio", "detached active record")

    let selected = select_desk(pair, "home").unwrap()
    check(selected.generation == 3 and selected.active == "home" and pair.active == "studio", "select by ID")
    check(active_desk(selected).unwrap().action_title == "", "previous action cleared")
    test_unibar(pair, selected)
    test_move(pair)
    test_removal(pair)
    test_inspection(pair)
    test_commands()
    let named = rename_desk(selected, "studio", "Atelier λ").unwrap()
    check(named.generation == 4 and named.active == "home", "background rename")
    check(named.tabs[1].title == "Atelier λ" and selected.tabs[1].title == "Studio", "preserved title")
    let back = select_desk(named, "studio").unwrap()
    let current = active_desk(back).unwrap()
    check(current.id == "studio" and current.package_id == "sample.paint" and
          current.view_id == "drawing" and current.action_title == "Inspect layers", "preserved binding")
    check(back.active == pair.active and back.generation == 5 and back.generation != pair.generation,
          "stale event after switching away and back")
    let mut retained = back.tabs[0]
    retained.title = "Changed in newer frame"
    check(named.tabs[0].title == "Studio" and home.tabs[0].title == "Studio", "detached unchanged rows")

    let mut partial = editor()
    partial.action_title = ""
    check(add_desk(home, partial).is_error(), "incomplete action")
    partial.action_title = "Inspect"
    partial.action_id = " "
    check(add_desk(home, partial).is_error(), "blank action ID")
    partial.action_id = "inspect"
    partial.application = ""
    check(add_desk(home, partial).is_error(), "action without application")
    partial.application = "  "
    check(add_desk(home, partial).is_error(), "blank application label")
    check(home.tabs.len() == 1 and home.generation == 1, "failed edits leave the frame intact")

    let last = desk_strip { tabs: pair.tabs, active: pair.active, generation: 9223372036854775807 }
    check(select_desk(last, "home").is_error(), "selection cannot wrap")
    check(rename_desk(last, "studio", "New").is_error(), "rename cannot wrap")
    check(add_desk(last, blank("extra", "New")).is_error(), "addition cannot wrap")
    check(remove_desk(last, "studio").is_error(), "removal cannot wrap")
    check(active_desk(last).unwrap().id == "studio", "last generation readable")
    test_edge("left", true, false)
    test_edge("right", true, false)
    test_edge("top", true, true)
    test_edge("bottom", false, false)
    check(drawer_in_unibar(drawer_setting { edge: "", anchor: 500 }).is_error(), "missing drawer edge")
    check(drawer_in_unibar(drawer_setting { edge: "Top", anchor: 10 }).is_error(), "unknown drawer edge")
    check(system_inlay("activity").unwrap() == "Activity", "activity inlay")
    check(system_inlay("settings").unwrap() == "Settings", "settings inlay")
    check(system_inlay("terminal").unwrap() == "Terminal", "terminal inlay")
    check(system_inlay("").is_error(), "missing inlay")
    check(system_inlay("Terminal").is_error(), "case-sensitive inlay")
    check(system_inlay("unknown").is_error(), "unknown inlay")
    println("Desk strip checks passed")
    return 0
end fn
