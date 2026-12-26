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
