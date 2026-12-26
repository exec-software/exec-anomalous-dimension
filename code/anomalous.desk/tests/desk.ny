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
