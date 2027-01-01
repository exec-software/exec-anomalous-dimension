# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.reactor

import nil.std.core
import nil.std.nildata
import nil.std.text
import anomalous.application
import anomalous.desk

# A trusted host verifies the executable separately and supplies a fresh
# incarnation for every installation, even when the version is unchanged.
pub struct reactor_package
    package_id: text
    package_version: text
    generation: text
    declaration: text
end struct

# The host owns actual placement limits. An unavailable module prevents
# every layout containing it from being placed on this desk.
pub struct reactor_target
    desk: desk_snapshot
    cell_id: text
    free_cards: i64
    free_profiles: i64
    unavailable: array<text>
end struct

pub struct placement_plan
    command_id: text
    package_id: text
    package_version: text
    package_title: text
    desk_id: text
    cell_id: text
    new_profile: bool
    view_id: text
    arrangement: text
    modules: array<text>
end struct

# Personal links are desk navigation. Only commands can request placement.
pub struct reactor_profile
    desk_id: text
    view_id: text
    title: text
end struct

pub struct reactor_view
    view_id: text
    title: text
    command_id: text
    enabled: bool
end struct

pub struct reactor_section
    package_id: text
    title: text
    default_view_id: text
    default_command_id: text
    default_enabled: bool
    create_profile: desk_command
    shipped: array<reactor_view>
    personal: array<reactor_profile>
    tools: array<desk_command>
end struct

# Host-private state. Only detached discovery rows go to the caller.
struct entry
    row: desk_command
    view_title: text
    view_id: text
    arrangement: text
    modules: array<text>
end struct

struct registration
    edition: reactor_package
    title: text
    module_ids: array<text>
    preferred: Option<entry>
    entries: array<entry>
end struct

pub class reactor_catalogue
    active: bool
    revision: i64
    packages: array<registration>
end class

pub class reactor_palette
    catalogue: reactor_catalogue
    revision: i64
    desk_id: text
    profile_owner: text
    view_id: text
    generation: i64
    page_revision: i64
    link_revision: i64
    cell_id: text
    selected_card: text
    selected_atom: text
    selected_module: text
    selected_package: text
    rows: array<desk_command>
    active: bool
end class

# These readers only see the result of open_application.
fn field(row: Value, key: text) -> Value
    return object_get(row, key).unwrap().unwrap_or(null_value().unwrap())
end fn

fn word(row: Value, key: text) -> text
    return text_value(field(row, key)).unwrap_or("")
end fn

fn records(row: Value, key: text) -> array<Value>
    let list = field(row, key)
    let items: array<Value> = []
    let count = size(list).unwrap_or(0)
    let mut i: i64 = 0
    while i < count
        items.push(array_get(list, i).unwrap().unwrap())
        i = i + 1
    end while
    return items
end fn

fn strings(row: Value, key: text) -> array<text>
    let values: array<text> = []
    for item in records(row, key)
        values.push(text_value(item).unwrap())
    end for
    return values
end fn

fn keywords(row: Value, key: text) -> text
    let mut result = ""
    for value in strings(row, key)
        result = result + " " + value
    end for
    return result
end fn

fn choice(id: text, title: text, group: text, keywords: text, view_id: text,
          arrangement: text, modules: array<text>) -> entry
    let row = desk_command { id: id, title: title, group: group, keywords: keywords,
                             key: 0, mods: 0, enabled: true }
    return entry { row: row, view_title: "", view_id: view_id, arrangement: arrangement, modules: modules }
end fn

fn layout_entry(view: Value, id: text, title: text, group: text) -> entry
    let lattice = field(view, "lattice")
    let keys = "add preset " + word(view, "description") + keywords(view, "tags")
    let item = choice(id, title, group, keys, word(view, "id"), word(lattice, "arrangement"),
                      strings(lattice, "modules"))
    item.view_title = word(view, "title")
    return item
end fn

fn project(app: Value, edition: reactor_package, names: array<text>) -> registration
    let id = edition.package_id
    let title = word(app, "title")
    let mut preferred: Option<entry> = Option.None
    let rows: array<entry> = []
    rows.push(choice("create." + id, "New " + title + " profile", "Desks",
        "create personal workbench application " + id, "", "", []))
    let selected = select_view(app, "")
    if selected.is_ok() then
        let first = selected.unwrap()
        let preset = layout_entry(first, "preset." + id, "Place " + title + " layout", title)
        if preset.modules.len() > 1 then
            rows.push(preset)
        else
            # Reuse the card command, retaining the view metadata for a package drop.
            preset.row.id = "place." + preset.modules[0]
        end if
        preferred = Option.Some(preset)
        for view in records(app, "views")
            let view_id = word(view, "id")
            if view_id != preset.view_id then
                rows.push(layout_entry(view, "view." + id + ":" + view_id,
                    "Place " + word(view, "title"), title))
            end if
        end for
    end if
    for block in records(app, "modules")
        if word(block, "kind") == "card" then
            let key = word(block, "id")
            let info = field(block, "discovery")
            let terms = "add atom " + key + " " + word(info, "category") +
                keywords(info, "keywords") + " " + word(info, "description")
            rows.push(choice("place." + key, "Place " + word(info, "title"), title, terms, "", "", [key]))
        end if
    end for
    return registration { edition: edition, title: title, module_ids: names, preferred: preferred, entries: rows }
end fn

pub fn open_catalogue() -> reactor_catalogue
    return reactor_catalogue { active: true, revision: 0, packages: [] }
end fn

pub fn close_catalogue(catalogue: reactor_catalogue) -> bool
    let mut held = catalogue
    if not held.active then return false end if
    held.active = false
    held.packages = []
    return true
end fn

# Overlapping reverse-domain namespaces can share a module ID. Reject
# those before publishing any part of the candidate.
pub fn register_application(catalogue: reactor_catalogue, candidate: reactor_package) -> Result<i64, text>
    if not catalogue.active or catalogue.revision == 9223372036854775807 or
       catalogue.packages.len() >= 32 then return Result.Error("Catalogue unavailable or full") end if
    if is_blank(candidate.generation) or candidate.generation.len() > 128 then
        return Result.Error("Invalid package incarnation")
    end if
    let loaded = open_application(candidate.declaration)
    if loaded.is_error() then return Result.Error(loaded.unwrap_error()) end if
    let app = loaded.unwrap()
    if word(app, "id") != candidate.package_id or word(app, "version") != candidate.package_version then
        return Result.Error("Package edition differs from the installed edition")
    end if
    let names = discover_modules(app, "")
    let mut total: i64 = 0
    for installed in catalogue.packages
        if installed.edition.package_id == candidate.package_id then return Result.Error("Package already registered") end if
        for previous in installed.module_ids
            for name in names
                if previous == name then return Result.Error("Module ID already registered") end if
            end for
        end for
        total = total + installed.entries.len()
    end for
    let edition = reactor_package { package_id: candidate.package_id, package_version: candidate.package_version,
                                    generation: candidate.generation, declaration: candidate.declaration }
    let installed = project(app, edition, names)
    if installed.entries.len() < 2 then return Result.Error("The package offers no cards") end if
    if total + installed.entries.len() > 512 then return Result.Error("Too many placement commands") end if
    let mut held = catalogue
    held.packages.push(installed)
    held.revision = held.revision + 1
    return Result.Ok(held.revision)
end fn

pub fn remove_application(catalogue: reactor_catalogue, package_id: text, generation: text) -> bool
    if not catalogue.active then return false end if
    let kept: array<registration> = []
    for item in catalogue.packages
        if item.edition.package_id != package_id or item.edition.generation != generation then
            kept.push(item)
        end if
    end for
    if kept.len() == catalogue.packages.len() then return false end if
    if catalogue.revision == 9223372036854775807 then return close_catalogue(catalogue) end if
    let mut held = catalogue
    held.packages = kept
    held.revision = held.revision + 1
    return true
end fn

fn available(item: entry, target: reactor_target) -> bool
    if item.modules.len() == 0 then return target.free_profiles > 0 end if
    if item.modules.len() > target.free_cards then return false end if
    for id in item.modules
        for blocked in target.unavailable
            if id == blocked then return false end if
        end for
    end for
    return true
end fn

fn valid_target(target: reactor_target) -> bool
    let desk = target.desk
    return not is_blank(target.cell_id) and not is_blank(desk.tab.id) and desk.generation >= 0 and
        desk.revision >= 0 and desk.link_revision >= 0 and target.free_cards >= 0 and target.free_profiles >= 0
end fn

pub fn open_palette(catalogue: reactor_catalogue, target: reactor_target) -> reactor_palette
    let desk = target.desk
    let mut palette = reactor_palette { catalogue: catalogue, revision: catalogue.revision,
        desk_id: desk.tab.id, profile_owner: desk.tab.package_id, view_id: desk.tab.view_id,
        generation: desk.generation, page_revision: desk.revision, link_revision: desk.link_revision,
        cell_id: target.cell_id, selected_card: "", selected_atom: "",
        selected_module: "", selected_package: "", rows: [], active: false }
    if not catalogue.active or not valid_target(target) then return palette end if
    for shape in desk.shapes
        if shape.selected then
            if palette.selected_atom != "" or is_blank(shape.card_id) or is_blank(shape.atom_id) or
               is_blank(shape.module_id) or is_blank(shape.package_id) then return palette end if
            palette.selected_card = shape.card_id
            palette.selected_atom = shape.atom_id
            palette.selected_module = shape.module_id
            palette.selected_package = shape.package_id
        end if
    end for
    for installed in catalogue.packages
        for item in installed.entries
            let row = item.row
            palette.rows.push(desk_command { id: row.id, title: row.title, group: row.group,
                keywords: row.keywords, key: 0, mods: 0, enabled: available(item, target) })
        end for
    end for
    palette.active = true
    return palette
end fn

fn current_palette(palette: reactor_palette) -> bool
    return palette.active and palette.catalogue.active and palette.catalogue.revision == palette.revision
end fn

pub fn palette_commands(palette: reactor_palette, query: text) -> array<desk_command>
    if not current_palette(palette) then return [] end if
    return search_commands(palette.rows, query)
end fn

fn matches_section(section: reactor_section, title: text, keywords: text, query: text) -> bool
    if query == "" then return true end if
    let row = desk_command { id: "", title: title, group: section.title, key: 0, mods: 0,
        keywords: section.package_id + " " + keywords, enabled: true }
    return search_commands([row], query).len() > 0
end fn

fn include_view(section: reactor_section, item: entry, enabled: bool, query: text)
    if matches_section(section, item.view_title, item.view_id + " " + item.row.keywords, query) then
        section.shipped.push(reactor_view { view_id: item.view_id, title: item.view_title,
            command_id: item.row.id, enabled: enabled })
    end if
end fn

# The host selects visible tabs. Keep the application actions available
# on a matching section even when the search narrows its child lists.
pub fn palette_toolbox(palette: reactor_palette, visible_tabs: array<desk_tab>, query: text)
        -> array<reactor_section>
    if not current_palette(palette) then return [] end if
    let sections: array<reactor_section> = []
    # An empty search detaches the rows in registration order. Each package
    # starts with its create command, followed by shipped views and cards.
    let rows = palette_commands(palette, "")
    let mut offset: i64 = 0
    for installed in palette.catalogue.packages
        let id = installed.edition.package_id
        let section = reactor_section { package_id: id, title: installed.title, create_profile: rows[offset],
            default_view_id: "", default_command_id: "", default_enabled: false, shipped: [], personal: [], tools: [] }
        if installed.preferred.is_some() then
            let preset = installed.preferred.unwrap()
            section.default_view_id = preset.view_id
            section.default_command_id = preset.row.id
            for row in rows
                if row.id == preset.row.id then section.default_enabled = row.enabled end if
            end for
            include_view(section, preset, section.default_enabled, query)
        end if
        for item in installed.entries
            let row = rows[offset]
            offset = offset + 1
            if item.view_id != "" then
                if item.view_id != section.default_view_id then include_view(section, item, row.enabled, query) end if
            else if item.modules.len() > 0 and matches_section(section, row.title, row.keywords, query) then
                section.tools.push(row)
            end if
        end for
        for tab in visible_tabs
            if tab.personal and tab.package_id == id and not is_blank(tab.id) and not is_blank(tab.title) and
               matches_section(section, tab.title, tab.view_id + " " + tab.id, query) then
                section.personal.push(reactor_profile { desk_id: tab.id, view_id: tab.view_id, title: tab.title })
            end if
        end for
        if section.shipped.len() > 0 or section.tools.len() > 0 or section.personal.len() > 0 or
           matches_section(section, section.create_profile.title, section.create_profile.keywords, query) then
            sections.push(section)
        end if
    end for
    return sections
end fn

pub fn close_palette(palette: reactor_palette) -> bool
    let mut held = palette
    let active = held.active
    held.active = false
    held.rows = []
    return active
end fn

fn unchanged(palette: reactor_palette, target: reactor_target) -> bool
    let desk = target.desk
    if not valid_target(target) or desk.tab.id != palette.desk_id or desk.tab.package_id != palette.profile_owner or
       desk.tab.view_id != palette.view_id or desk.generation != palette.generation or
       desk.revision != palette.page_revision or desk.link_revision != palette.link_revision or
       target.cell_id != palette.cell_id then return false end if
    let mut selected = false
    for shape in desk.shapes
        if shape.selected then
            if selected or palette.selected_atom == "" or shape.atom_id != palette.selected_atom or
               shape.card_id != palette.selected_card or shape.module_id != palette.selected_module or
               shape.package_id != palette.selected_package then return false end if
            selected = true
        end if
    end for
    return selected == (palette.selected_atom != "")
end fn

# Spend the palette on any attempt. Resolve the ID from the private
# registration, ignoring client labels, enabled flags and row positions.
pub fn resolve_placement(palette: reactor_palette, id: text, current: reactor_package,
                         target: reactor_target) -> Result<placement_plan, text>
    let fresh = current_palette(palette)
    let rows = palette.rows
    close_palette(palette)
    if not fresh or not unchanged(palette, target) then return Result.Error("Reopen the palette on the current desk") end if
    let mut enabled = false
    for row in rows
        if row.id == id and row.enabled then enabled = true end if
    end for
    if not enabled then return Result.Error("Unknown or unavailable placement") end if
    for installed in palette.catalogue.packages
        let edition = installed.edition
        if current.package_id == edition.package_id and current.package_version == edition.package_version and
           current.generation == edition.generation and current.declaration == edition.declaration then
            for item in installed.entries
                if item.row.id == id then
                    if not available(item, target) then return Result.Error("The placement no longer fits") end if
                    let modules: array<text> = []
                    for key in item.modules
                        modules.push(key)
                    end for
                    return Result.Ok(placement_plan { command_id: id, package_id: edition.package_id,
                        package_version: edition.package_version, package_title: installed.title,
                        desk_id: palette.desk_id, cell_id: palette.cell_id, new_profile: modules.len() == 0,
                        view_id: item.view_id, arrangement: item.arrangement, modules: modules })
                end if
            end for
        end if
    end for
    return Result.Error("The installed package or selected command changed")
end fn

# The host uses the same action for a package drop and return to default.
# A one-card preset shares an ID with its tool, but a tool alone has no view.
pub fn resolve_default(palette: reactor_palette, current: reactor_package, target: reactor_target)
        -> Result<placement_plan, text>
    if current_palette(palette) then
        for installed in palette.catalogue.packages
            if installed.edition.package_id == current.package_id and installed.preferred.is_some() then
                let preset = installed.preferred.unwrap()
                let resolved = resolve_placement(palette, preset.row.id, current, target)
                if resolved.is_error() then return resolved end if
                let plan = resolved.unwrap()
                plan.view_id = preset.view_id
                plan.arrangement = preset.arrangement
                return Result.Ok(plan)
            end if
        end for
    end if
    close_palette(palette)
    return Result.Error("No current default view for this package")
end fn
