# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.uniscreen

import nil.std.core
import nil.std.io
import nil.std.text
import anomalous.desk
import oculus.lambda.desk_actions

# The guest uses a fixed list of remappable commands. Derive the slot
# and key choices from the very same source file compiled into the image.
fn main() -> i32
    let rows: array<desk_command> = []
    let mut action: i64 = 1
    let mut slot: i64 = -1
    while action <= action_quit
        if desk_key(action) != 0 then
            if action == action_reactor then slot = rows.len() end if
            rows.push(desk_command { id: desk_id(action), title: desk_title(action), group: "Desk",
                keywords: "", key: desk_key(action), mods: desk_mods(action), enabled: true })
        end if
        action = action + 1
    end while
    if rows.len() != 9 or slot < 0 then return 1 end if
    let defaults = bind_commands(rows, []).unwrap()
    let hits = search_commands(defaults, "reactor")
    if hits.len() != 1 or hits[0].id != "reactor" then return 2 end if
    let original = desk_key(action_reactor)
    let taken = desk_key(action_settings)
    if command_for(defaults, original, 0) != "reactor" or command_for(defaults, taken, 0) != "settings" or
       command_for(defaults, 107, 2) != "commands" then return 3 end if
    let conflict = desk_binding { id: hits[0].id, key: taken, mods: 0 }
    if bind_commands(defaults, [conflict]).is_ok() then return 4 end if
    let change = desk_binding { id: hits[0].id, key: 106, mods: 0 }
    let changed = bind_commands(defaults, [change]).unwrap()
    if command_for(changed, original, 0) != "" or command_for(changed, change.key, 0) != hits[0].id or
       command_for(defaults, original, 0) != hits[0].id then return 5 end if
    println(Convert.i64_to_text(slot) + " " + from_byte(original) + " " + from_byte(taken) + " " + from_byte(change.key))
    return 0
end fn
