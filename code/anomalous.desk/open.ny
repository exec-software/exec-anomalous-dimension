# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.desk

import nil.std.core
import nil.std.text

# The host supplies the package, view and action after resolving its own
# permissions. These fields describe what to display on a single canvas.
pub struct desk_tab
    id: text
    title: text
    package_id: text
    application: text
    view_id: text
    action_id: text
    action_title: text
    personal: bool
end struct

pub struct desk_strip
    tabs: array<desk_tab>
    active: text
    generation: i64
end struct

pub fn empty_strip() -> desk_strip
    let tabs: array<desk_tab> = []
    return desk_strip { tabs: tabs, active: "", generation: 0 }
end fn

# Ny records can have aliases. Copy each row as well as the array so a
# later edit cannot change a retained frame, even when titles are equal.
fn copy_tab(tab: desk_tab, title: text) -> desk_tab
    return desk_tab {
        id: tab.id, title: title, package_id: tab.package_id,
        application: tab.application, view_id: tab.view_id,
        action_id: tab.action_id, action_title: tab.action_title,
        personal: tab.personal
    }
end fn

fn copy_tabs(strip: desk_strip) -> array<desk_tab>
    let mut tabs: array<desk_tab> = []
    for tab in strip.tabs
        tabs.push(copy_tab(tab, tab.title))
    end for
    return tabs
end fn

fn position(strip: desk_strip, id: text) -> i64
    let mut i: i64 = 0
    while i < strip.tabs.len()
        if strip.tabs[i].id == id then return i end if
        i = i + 1
    end while
    return -1
end fn

fn can_advance(strip: desk_strip) -> bool
    return strip.generation >= 0 and strip.generation < 9223372036854775807
end fn

pub fn add_desk(strip: desk_strip, tab: desk_tab) -> Result<desk_strip, text>
    if is_blank(tab.id) or is_blank(tab.title) then
        return Result.Error("A desk needs an ID and title")
    end if
    if position(strip, tab.id) >= 0 then return Result.Error("Duplicate desk ID") end if
    if is_whitespace(tab.package_id) or is_whitespace(tab.application) or is_whitespace(tab.view_id) then
        return Result.Error("Blank desk metadata")
    end if
    if tab.action_id != "" or tab.action_title != "" then
        if is_blank(tab.action_id) or is_blank(tab.action_title) or tab.application == "" then
            return Result.Error("An action needs an application, ID and title")
        end if
    end if
    if not can_advance(strip) then return Result.Error("Desk generation unavailable") end if
    let mut tabs = copy_tabs(strip)
    tabs.push(copy_tab(tab, tab.title))
    return Result.Ok(desk_strip { tabs: tabs, active: tab.id, generation: strip.generation + 1 })
end fn

pub fn select_desk(strip: desk_strip, id: text) -> Result<desk_strip, text>
    if position(strip, id) < 0 then return Result.Error("Unknown desk ID") end if
    if strip.active == id then return Result.Ok(strip) end if
    if not can_advance(strip) then return Result.Error("Desk generation unavailable") end if
    return Result.Ok(desk_strip { tabs: copy_tabs(strip), active: id, generation: strip.generation + 1 })
end fn

# The UNIBAR reads its application and action from this same snapshot.
pub fn active_desk(strip: desk_strip) -> Result<desk_tab, text>
    let index = position(strip, strip.active)
    if index < 0 then return Result.Error("No active desk") end if
    let tab = strip.tabs[index]
    return Result.Ok(copy_tab(tab, tab.title))
end fn

pub fn rename_desk(strip: desk_strip, id: text, title: text) -> Result<desk_strip, text>
    if is_blank(title) then return Result.Error("A desk needs a title") end if
    let index = position(strip, id)
    if index < 0 then return Result.Error("Unknown desk ID") end if
    if strip.tabs[index].title == title then return Result.Ok(strip) end if
    if not can_advance(strip) then return Result.Error("Desk generation unavailable") end if
    let mut tabs = copy_tabs(strip)
    tabs[index] = copy_tab(strip.tabs[index], title)
    return Result.Ok(desk_strip { tabs: tabs, active: strip.active, generation: strip.generation + 1 })
end fn

# The drop index names the final slot, including when moving to the right.
# Always detach the returned frame, even when the tab stays in its slot.
pub fn move_desk(strip: desk_strip, id: text, target_index: i64) -> Result<desk_strip, text>
    let source = position(strip, id)
    if is_blank(id) or source < 0 then return Result.Error("Unknown desk ID") end if
    if target_index < 0 or target_index >= strip.tabs.len() then
        return Result.Error("Invalid desk position")
    end if
    let selected = position(strip, strip.active)
    if is_blank(strip.active) or selected < 0 then return Result.Error("No active desk") end if
    let mut generation = strip.generation
    if generation < 0 then return Result.Error("Desk generation unavailable") end if
    if source != target_index then
        if not can_advance(strip) then return Result.Error("Desk generation unavailable") end if
        generation = generation + 1
    end if

    let mut tabs: array<desk_tab> = []
    let mut i: i64 = 0
    while i < strip.tabs.len()
        let mut from_index = i
        if i == target_index then from_index = source
        else if source <= i and i < target_index then from_index = i + 1
        else if target_index < i and i <= source then from_index = i - 1
        end if
        let tab = strip.tabs[from_index]
        if is_blank(tab.id) then return Result.Error("A desk needs an ID") end if
        if (tab.id == id and from_index != source) or (tab.id == strip.active and from_index != selected) then
            return Result.Error("Duplicate desk ID")
        end if
        tabs.push(copy_tab(tab, tab.title))
        i = i + 1
    end while
    return Result.Ok(desk_strip { tabs: tabs, active: strip.active, generation: generation })
end fn

# Removing a desk retires the whole frame, even if the active ID survives.
# The host still owns its controls and any grants tied to the removed desk.
pub fn remove_desk(strip: desk_strip, id: text) -> Result<desk_strip, text>
    let index = position(strip, id)
    if is_blank(id) or index < 0 then return Result.Error("Unknown desk ID") end if
    if not can_advance(strip) then return Result.Error("Desk generation unavailable") end if
    if is_blank(strip.active) or position(strip, strip.active) < 0 then
        return Result.Error("No active desk")
    end if
    let mut tabs: array<desk_tab> = []
    let mut i: i64 = 0
    for tab in strip.tabs
        if i != index then
            if is_blank(tab.id) then return Result.Error("A desk needs an ID") end if
            if tab.id == id then return Result.Error("Duplicate desk ID") end if
            tabs.push(copy_tab(tab, tab.title))
        end if
        i = i + 1
    end for
    let mut active = strip.active
    if active == id then
        # The right neighbor occupies the removed tab's former position.
        if tabs.len() == 0 then active = ""
        else if index < tabs.len() then active = tabs[index].id
        else active = tabs[index - 1].id
        end if
    end if
    return Result.Ok(desk_strip { tabs: tabs, active: active, generation: strip.generation + 1 })
end fn

# Position along the edge in thousandths, measured from the top on a
# vertical edge or from the left on a horizontal edge.
pub struct drawer_setting
    edge: text
    anchor: i64
end struct

pub fn drawer_in_unibar(setting: drawer_setting) -> Result<bool, text>
    if setting.anchor < 0 or setting.anchor > 1000 then
        return Result.Error("Drawer anchor must be between 0 and 1000")
    end if
    if setting.edge == "top" then return Result.Ok(true) end if
    if setting.edge == "bottom" then return Result.Ok(false) end if
    if setting.edge == "left" or setting.edge == "right" then
        return Result.Ok(setting.anchor < 500)
    end if
    return Result.Error("Unknown drawer edge")
end fn

# A single read of the current strip and host-supplied presentation state.
pub struct unibar_frame
    tab: desk_tab
    generation: i64
    layer: text
    drawer_in_menu: bool
end struct

pub fn describe_unibar(strip: desk_strip, setting: drawer_setting, layer: text) -> Result<unibar_frame, text>
    if layer != "desktop" and layer != "wiring" then return Result.Error("Unknown UNIBAR layer") end if
    let tab = active_desk(strip)
    if tab.is_error() then return Result.Error(tab.unwrap_error()) end if
    let folded = drawer_in_unibar(setting)
    if folded.is_error() then return Result.Error(folded.unwrap_error()) end if
    return Result.Ok(unibar_frame {
        tab: tab.unwrap(), generation: strip.generation, layer: layer, drawer_in_menu: folded.unwrap()
    })
end fn

# Resolve display labels only. The desktop host owns each live inlay.
pub fn system_inlay(id: text) -> Result<text, text>
    if id == "activity" then return Result.Ok("Activity") end if
    if id == "settings" then return Result.Ok("Settings") end if
    if id == "terminal" then return Result.Ok("Terminal") end if
    return Result.Error("Unknown system inlay")
end fn

# The host selects the metadata visible to this caller. A snapshot contains
# no payload, grant, executable action or reference to a live control.
pub struct desk_shape
    card_id: text
    atom_id: text
    module_id: text
    package_id: text
    title: text
    state: text
    selected: bool
    staged: bool
end struct

pub struct shape_port
    atom_id: text
    port_id: text
    direction: text
    content_type: text
end struct

pub struct desk_wire
    source_atom: text
    source_port: text
    target_atom: text
    target_port: text
    connected: bool
end struct

pub struct desk_snapshot
    tab: desk_tab
    generation: i64
    revision: i64
    link_revision: i64
    shapes: array<desk_shape>
    ports: array<shape_port>
    wires: array<desk_wire>
end struct

fn copy_shape(row: desk_shape) -> desk_shape
    return desk_shape { card_id: row.card_id, atom_id: row.atom_id, module_id: row.module_id,
        package_id: row.package_id, title: row.title, state: row.state,
        selected: row.selected, staged: row.staged }
end fn

fn shape_index(rows: array<desk_shape>, atom: text) -> i64
    let mut i: i64 = 0
    while i < rows.len()
        if rows[i].atom_id == atom then return i end if
        i = i + 1
    end while
    return -1
end fn

fn port_index(rows: array<shape_port>, atom: text, port: text) -> i64
    let mut i: i64 = 0
    while i < rows.len()
        if rows[i].atom_id == atom and rows[i].port_id == port then return i end if
        i = i + 1
    end while
    return -1
end fn

pub fn inspect_desk(strip: desk_strip, revision: i64, link_revision: i64,
        shapes: array<desk_shape>, ports: array<shape_port>, wires: array<desk_wire>)
        -> Result<desk_snapshot, text>
    if strip.generation < 0 or revision < 0 or link_revision < 0 then
        return Result.Error("Negative desk generation or revision")
    end if
    let mut i: i64 = 0
    while i < strip.tabs.len()
        let id = strip.tabs[i].id
        if is_blank(id) or position(strip, id) != i then return Result.Error("Invalid desk ID") end if
        i = i + 1
    end while
    let active = active_desk(strip)
    if active.is_error() then return Result.Error(active.unwrap_error()) end if
    let atoms: array<desk_shape> = []
    for row in shapes
        if is_blank(row.card_id) or is_blank(row.atom_id) or is_blank(row.module_id)
            or is_blank(row.package_id) or is_blank(row.title) or is_blank(row.state) then
            return Result.Error("Incomplete shape metadata")
        end if
        if shape_index(atoms, row.atom_id) >= 0 then return Result.Error("Duplicate atom ID") end if
        atoms.push(copy_shape(row))
    end for
    let endpoints: array<shape_port> = []
    for port in ports
        if shape_index(atoms, port.atom_id) < 0 or is_blank(port.port_id) or is_blank(port.content_type)
            or (port.direction != "in" and port.direction != "out") then
            return Result.Error("Invalid shape port")
        end if
        if port_index(endpoints, port.atom_id, port.port_id) >= 0 then return Result.Error("Duplicate port ID") end if
        endpoints.push(shape_port { atom_id: port.atom_id, port_id: port.port_id,
            direction: port.direction, content_type: port.content_type })
    end for
    let links: array<desk_wire> = []
    for wire in wires
        let source = port_index(endpoints, wire.source_atom, wire.source_port)
        let target = port_index(endpoints, wire.target_atom, wire.target_port)
        if source < 0 or target < 0 then return Result.Error("Unknown wire endpoint") end if
        if endpoints[source].direction != "out" or endpoints[target].direction != "in"
            or endpoints[source].content_type != endpoints[target].content_type then
            return Result.Error("Incompatible wire endpoints")
        end if
        for link in links
            if link.target_atom == wire.target_atom and link.target_port == wire.target_port then
                return Result.Error("Duplicate wire input")
            end if
        end for
        links.push(desk_wire { source_atom: wire.source_atom, source_port: wire.source_port,
            target_atom: wire.target_atom, target_port: wire.target_port, connected: wire.connected })
    end for
    return Result.Ok(desk_snapshot { tab: active.unwrap(), generation: strip.generation,
        revision: revision, link_revision: link_revision, shapes: atoms, ports: endpoints, wires: links })
end fn

pub fn inspect_shape(snapshot: desk_snapshot, atom_id: text) -> Result<desk_shape, text>
    let index = shape_index(snapshot.shapes, atom_id)
    if index < 0 then return Result.Error("Unknown atom ID") end if
    return Result.Ok(copy_shape(snapshot.shapes[index]))
end fn

# The host supplies the catalogue, checks availability and dispatches IDs.
# Only metadata and normalized shortcuts travel through this module.
pub struct desk_command
    id: text
    title: text
    group: text
    keywords: text
    enabled: bool
    key: i64
    mods: i64
end struct

pub struct desk_binding
    id: text
    key: i64
    mods: i64
end struct

fn copy_command(row: desk_command) -> desk_command
    return desk_command { id: row.id, title: row.title, group: row.group, keywords: row.keywords,
        enabled: row.enabled, key: row.key, mods: row.mods }
end fn

# Shift 1, Ctrl 2, Alt 4, Meta 8. Leave Ctrl+Alt available for text entry.
fn valid_shortcut(key: i64, mods: i64) -> bool
    if key == 0 then return mods == 0 end if
    if mods < 0 or mods > 15 or (mods / 2) % 4 == 3 then return false end if
    return (key >= 97 and key <= 122) or (key >= 48 and key <= 57) or key == 47 or key == 96
end fn

pub fn shortcut_label(key: i64, mods: i64) -> text
    if key == 0 or not valid_shortcut(key, mods) then return "" end if
    let mut label = ""
    if (mods / 2) % 2 == 1 then label = label + "Ctrl+" end if
    if (mods / 4) % 2 == 1 then label = label + "Alt+" end if
    if mods % 2 == 1 then label = label + "Shift+" end if
    if mods >= 8 then label = label + "Meta+" end if
    return label + to_upper(from_byte(key))
end fn

pub fn bind_commands(commands: array<desk_command>, overrides: array<desk_binding>)
        -> Result<array<desk_command>, text>
    let rows: array<desk_command> = []
    let changed: array<bool> = []
    for row in commands
        if is_blank(row.id) or is_blank(row.title) then return Result.Error("A command needs an ID and title") end if
        if not valid_shortcut(row.key, row.mods) then return Result.Error("Invalid shortcut for " + row.title) end if
        for previous in rows
            if previous.id == row.id then return Result.Error("Duplicate command ID") end if
        end for
        rows.push(copy_command(row))
        changed.push(false)
    end for
    for binding in overrides
        let mut i: i64 = 0
        while i < rows.len() and rows[i].id != binding.id
            i = i + 1
        end while
        if i == rows.len() then return Result.Error("Unknown command ID") end if
        if changed[i] then return Result.Error("Duplicate binding for " + rows[i].title) end if
        if not valid_shortcut(binding.key, binding.mods) then return Result.Error("Unsupported shortcut") end if
        if (binding.key == 47 and binding.mods == 0) or (binding.key == 112 and binding.mods == 3) then
            return Result.Error(shortcut_label(binding.key, binding.mods) + " is reserved")
        end if
        changed[i] = true
        let row = rows[i]
        row.key = binding.key
        row.mods = binding.mods
    end for
    # Check the final assignment so two commands can exchange shortcuts.
    # A disabled command keeps its shortcut when the current desk changes.
    let mut i: i64 = 0
    while i < rows.len()
        let row = rows[i]
        let mut j: i64 = 0
        while row.key != 0 and j < i
            let prior = rows[j]
            if row.key == prior.key and row.mods == prior.mods then
                let mut owner = prior.title
                if changed[j] and not changed[i] then owner = row.title end if
                return Result.Error(shortcut_label(row.key, row.mods) + " is assigned to " + owner)
            end if
            j = j + 1
        end while
        i = i + 1
    end while
    return Result.Ok(rows)
end fn

pub fn command_for(commands: array<desk_command>, key: i64, mods: i64) -> text
    if key == 0 or not valid_shortcut(key, mods) then return "" end if
    for row in commands
        if row.enabled and row.key == key and row.mods == mods then return row.id end if
    end for
    return ""
end fn

pub fn search_commands(commands: array<desk_command>, query: text) -> array<desk_command>
    let words = split_whitespace(to_lower(query))
    let phrase = join(words, " ")
    let exact: array<desk_command> = []
    let prefix: array<desk_command> = []
    let other: array<desk_command> = []
    for row in commands
        let title = to_lower(row.title)
        if phrase == "" or title == phrase then exact.push(copy_command(row))
        else if starts_with(title, phrase) then prefix.push(copy_command(row))
        else
            let haystack = title + " " + to_lower(row.group + " " + row.keywords)
            let mut i: i32 = 0
            while i < words.length() and contains(haystack, words.get(i).unwrap())
                i = i + 1
            end while
            if i == words.length() then other.push(copy_command(row)) end if
        end if
    end for
    for item in prefix
        exact.push(item)
    end for
    for item in other
        exact.push(item)
    end for
    return exact
end fn
