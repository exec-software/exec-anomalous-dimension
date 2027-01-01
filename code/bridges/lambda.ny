# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.bridges.lambda

import nil.std.core
import nil.std.collections
import nil.std.nildata
import lambda.lattice.document
import lambda.lattice.operation
import lambda.host.manifest
import lambda.host.catalogue
import lambda.host.catalogue::{add_atom, atom_named}
import anomalous.application

# A host-side projection. Keep the declaration for verbs, requirements and
# package-level layouts. Neither discovery nor placement grants a capability.
pub struct lambda_package
    declaration: Value
    manifest: Manifests
    catalogue: Catalogue
    names: vec<text>
end struct

pub struct lambda_layout
    page: Lattice
    names: vec<text>
end struct

# These readers only see documents validated by open_application.
fn member(record: Value, key: text) -> Value
    return object_get(record, key).unwrap().unwrap_or(null_value().unwrap())
end fn

fn word(record: Value, key: text) -> text
    return text_value(member(record, key)).unwrap_or("")
end fn

fn item(items: Value, index: i64) -> Value
    return array_get(items, index).unwrap().unwrap()
end fn

fn exposure(kind_name: text) -> i32
    if kind_name == "card" then return exposes_card end if
    if kind_name == "bar" then return exposes_dock_action end if
    if kind_name == "backdrop" then return exposes_backdrop end if
    return none_owner
end fn

pub fn open_lambda(source: text) -> Result<lambda_package, text>
    let checked = open_application(source)
    if checked.is_error() then return Result.Error(checked.unwrap_error()) end if
    let root = checked.unwrap()
    let (id, s1) = intern(vec_new<text>(), word(root, "id"))
    let (title, s2) = intern(s1, word(root, "title"))
    let (version, s3) = intern(s2, word(root, "version"))
    let (vendor, s4) = intern(s3, word(root, "by"))
    let (initial, owner) = add_package(new_manifests(), id, title, version, vendor)
    let mut names = s4
    let mut held = initial
    let mut shelf = new_catalogue()
    let modules = member(root, "modules")
    let count = size(modules).unwrap()
    let mut i: i64 = 0
    while i < count
        let block = item(modules, i)
        let discovery = member(block, "discovery")
        let (key, s5) = intern(names, word(block, "id"))
        let (label, s6) = intern(s5, word(discovery, "title"))
        let (description, s7) = intern(s6, word(discovery, "description"))
        names = s7
        let (added, row) = add_module(held, owner, key, label, description)
        held = added
        let offered = word(block, "kind")
        if offered != "" then
            let role = exposure(offered)
            if role == none_owner then
                return Result.Error("unsupported Lambda exposure: " + offered)
            end if
            let (visible, _) = add_exposure(held, row, role, key, label, description)
            held = visible
            if role == exposes_card then
                let mut category = title
                let supplied = word(discovery, "category")
                if supplied != "" then
                    let (category_id, expanded) = intern(names, supplied)
                    category = category_id
                    names = expanded
                end if
                shelf = add_atom(shelf, names, key, label, description, category)
                let atom = atom_named(shelf, names, word(block, "id"))
                let panel = member(block, "settings")
                if kind(panel).unwrap_or("") == "object" then
                    let (term, extended) = intern(names, word(panel, "title"))
                    names = extended
                    shelf = add_keyword(shelf, atom, term)
                end if
                let keywords = member(discovery, "keywords")
                let words = size(keywords).unwrap()
                let mut k: i64 = 0
                while k < words
                    let (keyword, grown) = intern(names, text_value(item(keywords, k)).unwrap())
                    names = grown
                    shelf = add_keyword(shelf, atom, keyword)
                    k = k + 1
                end while
            end if
        end if

        let ports = member(block, "ports")
        let total = size(ports).unwrap_or(0)
        let mut j: i64 = 0
        while j < total
            let port = item(ports, j)
            let mut direction = port_accepts
            if word(port, "direction") == "out" then direction = port_provides end if
            let (port_id, s8) = intern(names, word(port, "id"))
            let (port_title, s9) = intern(s8, word(port, "title"))
            let accepts = member(port, "accepts")
            if size(accepts).unwrap() != 1 then
                return Result.Error("Lambda needs one content kind per port")
            end if
            let (content, s10) = intern(s9, text_value(item(accepts, 0)).unwrap())
            names = s10
            let (with_port, _) = add_port(held, row, direction, port_id, port_title, content, description)
            held = with_port
            j = j + 1
        end while
        i = i + 1
    end while
    let findings = check_manifests(held, names)
    if not is_sound(findings) then return Result.Error(finding_at(findings, 0)) end if
    return Result.Ok(lambda_package {
        declaration: root, manifest: held, catalogue: shelf, names: names
    })
end fn

fn arrangement_of(name: text) -> i32
    if name == "stack" then return arrange_stack end if
    if name == "columns" then return arrange_columns end if
    if name == "grid" then return arrange_grid end if
    if name == "hex" then return arrange_hex end if
    return none_index
end fn

# A package view is an arrangement of modules. It has no single owning
# module and therefore is not an extra module-level exposure.
fn materialize(pack: lambda_package, view: Value) -> Result<lambda_layout, text>
    let layout = member(view, "lattice")
    let (blank, initial) = new_page(word(view, "title"), "root")
    let (tile, strings) = apply(blank, Operation.ConvertCell(ConvertRequest {
        cell: "root", to_kind: kind_tile, arrangement: arrangement_of(word(layout, "arrangement"))
    }), initial)
    if not tile.ok then return Result.Error(tile.reason) end if
    let mut page = tile.page
    let mut names = strings
    let modules = member(layout, "modules")
    let count = size(modules).unwrap()
    let mut i: i64 = 0
    while i < count
        let key = text_value(item(modules, i)).unwrap()
        let atom = atom_named(pack.catalogue, pack.names, key)
        if atom == not_found then return Result.Error("Lambda needs a card: " + key) end if
        let title = text_of(pack.names, value_at(pack.catalogue.atom_title, atom))
        let (placed, grown) = apply(page, Operation.PlaceMolecule(PlaceRequest {
            cell: "root", molecule: key, card_id: "card." + key, title: title,
            at: Rect { x: none_index, y: none_index, width: none_index, height: none_index },
            index: none_index, region: ""
        }), names)
        if not placed.ok then return Result.Error(placed.reason) end if
        let (added, result) = apply(placed.page, Operation.AddAtom(AtomRequest {
            molecule: key, atom_id: "atom." + key, atom_type: key, index: none_index
        }), grown)
        if not added.ok then return Result.Error(added.reason) end if
        names = result
        page = added.page
        i = i + 1
    end while
    if not check(page) then return Result.Error("invalid Lambda lattice") end if
    return Result.Ok(lambda_layout { page: page, names: names })
end fn

pub fn lambda_view(source: text, view_id: text) -> Result<lambda_layout, text>
    let opened = open_lambda(source)
    if opened.is_error() then return Result.Error(opened.unwrap_error()) end if
    let pack = opened.unwrap()
    let chosen = select_view(pack.declaration, view_id)
    if chosen.is_error() then return Result.Error(chosen.unwrap_error()) end if
    return materialize(pack, chosen.unwrap())
end fn
