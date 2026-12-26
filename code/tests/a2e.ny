# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.a2e
import nil.std.core
import anomalous.warrant
import anomalous.desk
import fission

# Run main on both runtimes to initialize the real warrant constants.
# These are predictions. No provider, disk image or guest is available.
fn main() -> i32
    if next_state("prelaunch", "start").unwrap_or("") != "running" then return 1 end if
    if next_state("running", "pause").unwrap_or("") != "paused" then return 2 end if
    if next_state("paused", "resume").unwrap_or("") != "running" then return 3 end if
    if next_state("running", "resume").is_ok() then return 4 end if
    if next_state("stopped", "status").is_ok() then return 5 end if
    if next_state("running", "monitor").is_ok() then return 6 end if
    if not unattended_may(consequence_arrangement) then return 7 end if
    if unattended_may(consequence_execute) then return 8 end if
    if unattended_may(consequence_interrupt) then return 9 end if
    if unattended_may(consequence_destructive) then return 10 end if
    if unattended_may(999) then return 11 end if

    # Equal labels must not carry a guest action into a different context.
    let home = desk_tab {
        id: "home", title: "Control", package_id: "", application: "", view_id: "",
        action_id: "", action_title: "", personal: true
    }
    let guest = desk_tab {
        id: "guest", title: "Control", package_id: "org.anomalous.fission", application: "Fission",
        view_id: "overview", action_id: "status", action_title: "Status", personal: false
    }
    let strip = add_desk(add_desk(empty_strip(), home).unwrap(), guest).unwrap()
    let top = drawer_setting { edge: "right", anchor: 499 }
    let active = describe_unibar(strip, top, "desktop").unwrap()
    if active.tab.id != "guest" or active.tab.action_id != "status" then return 12 end if
    if active.generation != 2 or not active.drawer_in_menu then return 13 end if
    if add_desk(strip, guest).is_ok() or select_desk(strip, "absent").is_ok() then return 14 end if
    let switched = select_desk(strip, "home").unwrap()
    let bottom = drawer_setting { edge: "right", anchor: 500 }
    let current = describe_unibar(switched, bottom, "wiring").unwrap()
    if current.tab.id != "home" or current.tab.action_id != "" or not current.tab.personal then return 15 end if
    if current.generation != 3 or current.layer != "wiring" or current.drawer_in_menu then return 16 end if
    if strip.active != "guest" or active.generation == current.generation then return 17 end if
    return 0
end fn
