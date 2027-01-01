# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.tutor
import nil.std.core
import nil.std.io
import anomalous.tutor

# A local two-state menu. Input can be piped in tests. A real desktop gets
# identity and user origin only from its own trusted action dispatcher.
fn menu_button(opened: bool) -> tutor_control
    let action = if opened then "menu.close" else "menu.open" end if
    let revision: i64 = if opened then 1 else 0 end if
    return tutor_control { principal_id: "reader", session_id: "demo", action_id: action,
        instance_id: "menu", instance_generation: 1, revision: revision, visible: true, enabled: true }
end fn

fn main() -> i64
    let current = tutor_session { principal_id: "reader", session_id: "demo", generation: 1 }
    let show = tutor_step { id: "show", version: 1, action_id: "menu.open", instruction: "Type open to show the menu." }
    let hide = tutor_step { id: "hide", version: 1, action_id: "menu.close", instruction: "Type close to hide the menu." }
    let guide = tutor_guide { id: "menu", title: "Use the menu", version: 1, steps: [show, hide] }
    let sealed = seal_tutor_library(current, ["menu.open", "menu.close"], [guide])
    if sealed.status != "sealed" then return 1 end if
    let library = sealed.library
    let card = tutor_catalog(library)[0]
    println(card.title + " (type cancel to stop)")
    let started = request_tutor(library, current, card.id, card.version)
    if started.is_error() then return 2 end if
    let mut opened = false
    while true
        let pending = tutor_prompt(library).unwrap()
        if pending.phase == "complete" then
            println("Guide complete.")
            return 0
        end if
        let button = menu_button(opened)
        let shown = present_tutor_step(library, pending.ticket, button).unwrap()
        println(shown.instruction)
        let input = read_line_option().unwrap_or("")
        if input == "" or input == "cancel" then
            let stopped = cancel_tutor(library, shown.ticket, current).unwrap()
            if stopped.phase != "cancelled" then return 3 end if
            println("Guide cancelled.")
            return 0
        end if
        if (not opened and input == "open") or (opened and input == "close") then
            let event = tutor_activation { ticket: shown.ticket, principal_id: "reader", session_id: "demo",
                origin: "person", action_id: button.action_id, instance_id: button.instance_id,
                instance_generation: button.instance_generation, revision: button.revision }
            let step = complete_tutor_step(library, menu_button(opened), event)
            if step.is_error() then return 4 end if
            opened = not opened
        else
            println("That command is unavailable.")
        end if
    end while
    return 5
end fn
