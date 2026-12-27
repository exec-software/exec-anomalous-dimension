# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.a2e
import nil.std.core
import anomalous.warrant
import anomalous.desk
import fission

# Metadata only. An inactive saved connection carries no reading or grant.
fn inspect_usage(strip: desk_strip) -> i32
    let cpu = desk_shape { card_id: "card-0", atom_id: "atom-0", module_id: "org.anomalous.monitor.cpu",
        package_id: "org.anomalous.monitor", title: "CPU", state: "waiting", selected: false, staged: false }
    let peak = desk_shape { card_id: "card-2", atom_id: "atom-2", module_id: "org.anomalous.signal.peak",
        package_id: "org.anomalous.signal", title: "Peak", state: "waiting", selected: true, staged: false }
    let usage = "application/vnd.anomalous.usage-permille.v1"
    let output = shape_port { atom_id: cpu.atom_id, port_id: "usage", direction: "out", content_type: usage }
    let input = shape_port { atom_id: peak.atom_id, port_id: "usage", direction: "in", content_type: usage }
    let mut link = desk_wire { source_atom: cpu.atom_id, source_port: "usage",
        target_atom: peak.atom_id, target_port: "usage", connected: false }
    let saved = inspect_desk(strip, 4, 0, [cpu, peak], [output, input], [link]).unwrap()
    link.connected = true
    let live = inspect_desk(strip, 4, 1, [cpu, peak], [output, input], [link]).unwrap()
    if saved.wires[0].connected or not live.wires[0].connected then return 18 end if
    if live.revision != saved.revision or live.link_revision != saved.link_revision + 1 then return 19 end if
    let wrong = shape_port { atom_id: peak.atom_id, port_id: "usage", direction: "in", content_type: "text/plain" }
    if inspect_desk(strip, 4, 2, [cpu, peak], [output, wrong], [link]).is_ok() then return 20 end if
    link.target_port = "absent"
    if inspect_desk(strip, 4, 2, [cpu, peak], [output, input], [link]).is_ok() then return 21 end if
    if live.wires[0].target_port != "usage" or live.ports[1].content_type != usage then return 22 end if
    return 0
end fn

# The same command rows must dispatch identically on both runtimes.
# Placement is separate from permission to operate a guest.
fn check_commands() -> i32
    let status = desk_command { id: "place.org.anomalous.fission.status", title: "Place Guest status",
        group: "Fission", keywords: "vm", enabled: true, key: 115, mods: 2 }
    let control = desk_command { id: "place.org.anomalous.fission.lifecycle", title: "Place Guest lifecycle",
        group: "Fission", keywords: "vm", enabled: false, key: 108, mods: 2 }
    let rows = [status, control]
    if command_for(rows, 115, 2) != status.id then return 23 end if
    if command_for(rows, 108, 2) != "" then return 24 end if
    if command_for(rows, 115, 0) != "" or command_for(rows, 0, 0) != "" then return 25 end if
    # Ctrl+Alt is reserved for text input, even if a row claims it.
    let reserved = desk_command { id: status.id, title: status.title, group: status.group,
        keywords: status.keywords, enabled: true, key: 115, mods: 6 }
    if command_for([reserved], 115, 6) != "" then return 26 end if
    if command_for([control, status], 115, 2) != status.id then return 27 end if

    let shortcut = desk_binding { id: status.id, key: 103, mods: 2 }
    let mapped = bind_commands(rows, [shortcut]).unwrap()
    if command_for(mapped, 103, 2) != status.id or command_for(mapped, 115, 2) != "" then return 28 end if
    let hits = search_commands(mapped, "FIssion lifecycle")
    if hits.len() != 1 or hits[0].id != control.id or hits[0].enabled then return 29 end if
    let row = hits[0]
    row.enabled = true
    if command_for(mapped, 108, 2) != "" or status.key != 115 then return 30 end if
    let duplicate = desk_binding { id: control.id, key: 103, mods: 2 }
    if bind_commands(rows, [shortcut, duplicate]).is_ok() then return 31 end if
    return 0
end fn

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
    let usage = inspect_usage(switched)
    if usage != 0 then return usage end if
    return check_commands()
end fn
