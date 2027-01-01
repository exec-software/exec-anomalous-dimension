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

# The payload determines which interaction a host may offer. An application
# always discloses children on click. Its flag describes a default drop.
pub enum reactor_item
    Group
    Application(bool)
    DefaultView(reactor_view)
    ShippedView(reactor_view)
    CustomView(reactor_profile)
    CreateView(desk_command)
    Atom(desk_command)
    Desk(reactor_profile)
end enum

pub struct reactor_node
    id: text
    parent_id: text
    title: text
    package_id: text
    kind: reactor_item
end struct

# The host supplies visible desks and links to their parent workbenches.
# Each unlinked desk is a selectable root. There is no synthetic folder.
pub struct workbench_link
    child_id: text
    parent_id: text
end struct

pub struct workbench_node
    tab: desk_tab
    parent_id: text
    has_children: bool
    selected: bool
end struct

pub struct workbench_selection
    root_id: text
    strip: desk_strip
    unibar: unibar_frame
end struct

# Retain this one-shot snapshot in the host, never in a rendered row.
pub class reactor_workbenches
    active: bool
    generation: i64
    source: array<workbench_node>
    shown: array<i64>
end class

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
            let mut terms = "add atom " + key + " " + word(info, "category") +
                keywords(info, "keywords") + " " + word(info, "description")
            let panel = field(block, "settings")
            if kind(panel).unwrap_or("") == "object" then terms = terms + " " + word(panel, "title") end if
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

fn matches_row(title: text, group: text, keywords: text, query: text) -> bool
    if query == "" then return true end if
    let row = desk_command { id: "", title: title, group: group, key: 0, mods: 0, keywords: keywords, enabled: true }
    return search_commands([row], query).len() > 0
end fn

fn matches_section(section: reactor_section, title: text, keywords: text, query: text) -> bool
    return matches_row(title, section.title, "applications " + section.package_id + " " + keywords, query)
end fn

fn matches_create(section: reactor_section, query: text) -> bool
    let create = section.create_profile
    return matches_section(section, create.title, "new custom views " + create.keywords, query)
end fn

fn include_view(section: reactor_section, item: entry, enabled: bool, query: text)
    let role = if item.view_id == section.default_view_id then "default view " else "shipped views " end if
    if matches_section(section, item.view_title, role + item.view_id + " " + item.row.keywords, query) then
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
            else if item.modules.len() > 0 and matches_section(section, row.title, "atoms " + row.keywords, query) then
                section.tools.push(row)
            end if
        end for
        for tab in visible_tabs
            if tab.personal and tab.package_id == id and not is_blank(tab.id) and not is_blank(tab.title) and
               matches_section(section, tab.title, "custom views " + tab.view_id + " " + tab.id, query) then
                section.personal.push(reactor_profile { desk_id: tab.id, view_id: tab.view_id, title: tab.title })
            end if
        end for
        if section.shipped.len() > 0 or section.tools.len() > 0 or section.personal.len() > 0 or
           matches_create(section, query) then
            sections.push(section)
        end if
    end for
    return sections
end fn

fn tree_node(id: text, parent: text, title: text, package_id: text, kind: reactor_item) -> reactor_node
    return reactor_node { id: id, parent_id: parent, title: title, package_id: package_id, kind: kind }
end fn

fn tree_application(rows: array<reactor_node>, section: reactor_section, query: text)
    let id = section.package_id
    let app = "application/" + id
    rows.push(tree_node(app, "applications", section.title, id, reactor_item.Application(section.default_enabled)))
    let mut alternates = false
    for view in section.shipped
        if view.view_id == section.default_view_id then
            rows.push(tree_node(app + "/default", app, "Default · " + view.title, id, reactor_item.DefaultView(view)))
        else
            if not alternates then
                rows.push(tree_node(app + "/shipped", app, "Shipped views", id, reactor_item.Group))
                alternates = true
            end if
            rows.push(tree_node(app + "/view/" + view.view_id, app + "/shipped", view.title, id,
                reactor_item.ShippedView(view)))
        end if
    end for
    let create = section.create_profile
    let show_create = matches_create(section, query)
    if show_create or section.personal.len() > 0 then
        rows.push(tree_node(app + "/custom", app, "Custom views", id, reactor_item.Group))
        for link in section.personal
            rows.push(tree_node(app + "/personal/" + link.desk_id, app + "/custom", link.title, id,
                reactor_item.CustomView(link)))
        end for
        if show_create then
            rows.push(tree_node(app + "/create", app + "/custom", "New custom view", id, reactor_item.CreateView(create)))
        end if
    end if
    if section.tools.len() > 0 then
        rows.push(tree_node(app + "/atoms", app, "Atoms", id, reactor_item.Group))
        for tool in section.tools
            rows.push(tree_node(app + "/atom/" + tool.id, app + "/atoms", tool.title, id, reactor_item.Atom(tool)))
        end for
    end if
end fn

# Detached, depth-first rows. IDs are opaque and stable across reordering
# and filtering. A host can track disclosure state without parsing labels.
pub fn palette_tree(palette: reactor_palette, visible_tabs: array<desk_tab>, include_desks: bool, query: text)
        -> array<reactor_node>
    if not current_palette(palette) then return [] end if
    let rows: array<reactor_node> = []
    let sections = palette_toolbox(palette, visible_tabs, query)
    if sections.len() > 0 then
        rows.push(tree_node("applications", "", "Applications", "", reactor_item.Group))
        for section in sections
            tree_application(rows, section, query)
        end for
    end if
    if include_desks then
        let mut opened = false
        for tab in visible_tabs
            let terms = "desks " + tab.id + " " + tab.view_id + " " + tab.package_id
            if not is_blank(tab.id) and not is_blank(tab.title) and
               matches_row(tab.title, tab.application, terms, query) then
                if not opened then
                    rows.push(tree_node("desks", "", "Desks", "", reactor_item.Group))
                    opened = true
                end if
                let link = reactor_profile { desk_id: tab.id, view_id: tab.view_id, title: tab.title }
                rows.push(tree_node("desk/" + tab.id, "desks", tab.title, tab.package_id, reactor_item.Desk(link)))
            end if
        end for
    end if
    return rows
end fn

fn workbench_index(nodes: array<workbench_node>, id: text) -> i64
    let mut i: i64 = 0
    while i < nodes.len()
        if nodes[i].tab.id == id then return i end if
        i = i + 1
    end while
    return -1
end fn

# Validate the entire visible topology before filtering. References to
# hidden desks fail closed. A child cannot become a parent or link twice.
fn workbench_source(strip: desk_strip, links: array<workbench_link>) -> Result<array<workbench_node>, text>
    if strip.generation < 0 then return Result.Error("Invalid workbench generation") end if
    let nodes: array<workbench_node> = []
    for tab in strip.tabs
        if workbench_index(nodes, tab.id) >= 0 then return Result.Error("Duplicate workbench ID") end if
        # Use the desk contract for both metadata validation and ownership.
        let checked = add_desk(empty_strip(), tab)
        if checked.is_error() then return Result.Error(checked.unwrap_error()) end if
        nodes.push(workbench_node { tab: checked.unwrap().tabs[0], parent_id: "",
            has_children: false, selected: strip.active == tab.id })
    end for
    if nodes.len() == 0 then
        if strip.active != "" then return Result.Error("Empty strip has an active workbench") end if
    else if workbench_index(nodes, strip.active) < 0 then
        return Result.Error("No active workbench")
    end if
    for link in links
        let child = workbench_index(nodes, link.child_id)
        let parent = workbench_index(nodes, link.parent_id)
        if child < 0 or parent < 0 then return Result.Error("Unknown workbench link") end if
        if child == parent or nodes[child].parent_id != "" or nodes[child].has_children or
           nodes[parent].parent_id != "" then
            return Result.Error("A view needs exactly one top-level workbench")
        end if
        nodes[child].parent_id = link.parent_id
        nodes[parent].has_children = true
    end for
    return Result.Ok(nodes)
end fn

fn workbench_matches(tab: desk_tab, owner: text, query: text) -> bool
    let terms = "workbenches " + owner + " " + tab.id + " " + tab.package_id + " " + tab.view_id +
        " " + tab.action_title
    return matches_row(tab.title, tab.application, terms, query)
end fn

# Keep root and sibling order from the strip, regardless of link order.
# A matching child keeps the selectable parent in the results.
pub fn open_workbenches(visible: desk_strip, links: array<workbench_link>, query: text)
        -> Result<reactor_workbenches, text>
    let source = workbench_source(visible, links)
    if source.is_error() then return Result.Error(source.unwrap_error()) end if
    let nodes = source.unwrap()
    let shown: array<i64> = []
    let mut i: i64 = 0
    while i < nodes.len()
        let root = nodes[i]
        if root.parent_id == "" then
            let whole = workbench_matches(root.tab, "", query)
            let children: array<i64> = []
            if root.has_children then
                let mut j: i64 = 0
                while j < nodes.len()
                    let child = nodes[j]
                    if child.parent_id == root.tab.id and
                       (whole or workbench_matches(child.tab, root.tab.title, query)) then
                        children.push(j)
                    end if
                    j = j + 1
                end while
            end if
            if whole or children.len() > 0 then shown.push(i) end if
            for child in children
                shown.push(child)
            end for
        end if
        i = i + 1
    end while
    return Result.Ok(reactor_workbenches {
        active: true, generation: visible.generation, source: nodes, shown: shown })
end fn

pub fn workbench_rows(menu: reactor_workbenches) -> array<workbench_node>
    let rows: array<workbench_node> = []
    if not menu.active then return rows end if
    for index in menu.shown
        let node = menu.source[index]
        let tab = add_desk(empty_strip(), node.tab).unwrap().tabs[0]
        rows.push(workbench_node { tab: tab, parent_id: node.parent_id,
            has_children: node.has_children, selected: node.selected })
    end for
    return rows
end fn

pub fn close_workbenches(menu: reactor_workbenches) -> bool
    let mut held = menu
    let active = held.active
    held.active = false
    held.source = []
    held.shown = []
    return active
end fn

fn workbench_unchanged(before: workbench_node, after: workbench_node) -> bool
    let a = before.tab
    let b = after.tab
    return before.parent_id == after.parent_id and before.selected == after.selected and
        a.id == b.id and a.title == b.title and a.package_id == b.package_id and
        a.view_id == b.view_id and a.application == b.application and a.personal == b.personal and
        a.action_id == b.action_id and a.action_title == b.action_title
end fn

# Spend the snapshot even on refusal. The host supplies the currently
# visible strip and links under its desk lock. No action is dispatched.
pub fn resolve_workbench(menu: reactor_workbenches, id: text, visible: desk_strip,
                         links: array<workbench_link>, drawer: drawer_setting, layer: text)
        -> Result<workbench_selection, text>
    let source = menu.source
    let shown = menu.shown
    if not close_workbenches(menu) or menu.generation != visible.generation then
        return Result.Error("Reopen the workbench strip")
    end if
    let checked = workbench_source(visible, links)
    if checked.is_error() then return Result.Error(checked.unwrap_error()) end if
    let current = checked.unwrap()
    if current.len() != source.len() then return Result.Error("Workbench visibility changed") end if
    let tabs: array<desk_tab> = []
    let mut i: i64 = 0
    while i < current.len()
        if not workbench_unchanged(source[i], current[i]) then
            return Result.Error("Workbench context changed")
        end if
        tabs.push(current[i].tab)
        i = i + 1
    end while
    let mut root = ""
    for index in shown
        let item = current[index]
        if item.tab.id == id then
            root = if item.parent_id == "" then id else item.parent_id end if
        end if
    end for
    if root == "" then return Result.Error("Workbench is not visible") end if
    let strip = desk_strip { tabs: tabs, active: visible.active, generation: visible.generation }
    let selected = select_desk(strip, id)
    if selected.is_error() then return Result.Error(selected.unwrap_error()) end if
    let frame = describe_unibar(selected.unwrap(), drawer, layer)
    if frame.is_error() then return Result.Error(frame.unwrap_error()) end if
    return Result.Ok(workbench_selection {
        root_id: root, strip: selected.unwrap(), unibar: frame.unwrap() })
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
