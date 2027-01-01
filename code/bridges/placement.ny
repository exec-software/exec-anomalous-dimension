# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.bridges.placement

import nil.std.core
import nil.std.text
import anomalous.application
import anomalous.bridges.lambda
import anomalous.reactor
import lambda.lattice.document
import lambda.lattice.operation
import lambda.host.catalogue

# A desk snapshot can omit shapes. Every visible identity it does supply
# must still name the same atom in its original card on the live page.
fn matches_page(target: reactor_target, layout: lambda_layout) -> bool
    let page = layout.page
    if target.desk.revision != (page.revision as i64) or not check(page) then return false end if
    for shape in target.desk.shapes
        let atom = lambda.lattice.operation::atom_named(page, layout.names, shape.atom_id)
        if atom == none_index then return false end if
        let card = edge(page.atom_card, atom)
        if card != card_named(page, layout.names, shape.card_id) or
           text_of(layout.names, value_at(page.atom_type, atom)) != shape.module_id then return false end if
    end for
    return true
end fn

fn fits_tile(arrangement: text, actual: i32) -> bool
    return (arrangement == "columns" and actual == arrange_columns) or
           (arrangement == "stack" and actual == arrange_stack) or
           (arrangement == "grid" and actual == arrange_grid) or
           (arrangement == "hex" and actual == arrange_hex)
end fn

# Call under the host's desk lock. A prefix identifies one placement.
# Lambda's apply deep-copies page columns. Keep all intermediate results
# private, including the names table, until every atom has been placed.
pub fn place_lambda(palette: reactor_palette, id: text, current: reactor_package,
                    target: reactor_target, layout: lambda_layout, prefix: text)
                    -> Result<lambda_layout, text>
    return apply_placement(resolve_placement(palette, id, current, target), current, target, layout, prefix, false)
end fn

# A package drop requires a tile with the declared arrangement, even for
# a single card. The host owns any removal, publication and undo.
pub fn place_lambda_default(palette: reactor_palette, current: reactor_package,
                            target: reactor_target, layout: lambda_layout, prefix: text)
                            -> Result<lambda_layout, text>
    return apply_placement(resolve_default(palette, current, target), current, target, layout, prefix, true)
end fn

# Keep this private. Both public paths consume a fresh host palette and
# validate the edition before the first change to the candidate page.
fn apply_placement(resolved: Result<placement_plan, text>, current: reactor_package, target: reactor_target,
                   layout: lambda_layout, prefix: text, require_tile: bool) -> Result<lambda_layout, text>
    if resolved.is_error() then return Result.Error(resolved.unwrap_error()) end if
    let plan = resolved.unwrap()
    if plan.new_profile then return Result.Error("A new profile needs its own desk.") end if
    if plan.modules.len() == 0 or plan.modules.len() > target.free_cards then
        return Result.Error("The complete selection must fit on this desk.")
    end if
    if is_blank(prefix) or not matches_page(target, layout) then
        return Result.Error("Missing placement identity or stale Lambda page.")
    end if
    let cell = cell_named(layout.page, layout.names, plan.cell_id)
    if cell == none_index then return Result.Error("The destination cell is unavailable.") end if
    if (require_tile or plan.modules.len() > 1) and (value_at(layout.page.cell_kind, cell) != kind_tile or
       not fits_tile(plan.arrangement, value_at(layout.page.cell_arrangement, cell))) then
        return Result.Error("Choose a tile with the same arrangement as this view.")
    end if

    let opened = open_lambda(current.declaration)
    if opened.is_error() then return Result.Error(opened.unwrap_error()) end if
    let pack = opened.unwrap()
    let mut page = layout.page
    let mut names = copy_names(layout.names)
    let mut i: i64 = 0
    for key in plan.modules
        let index = Convert.i64_to_text(i)
        let molecule = prefix + "-molecule-" + index
        let card = prefix + "-card-" + index
        let atom = prefix + "-atom-" + index
        let owner = plan_module(pack.declaration, key, plan.desk_id, atom)
        if owner.is_error() then return Result.Error(owner.unwrap_error()) end if
        let row = lambda.host.catalogue::atom_named(pack.catalogue, pack.names, key)
        if row == not_found or owner.unwrap().surface != "card" then
            return Result.Error("The selected module has no Lambda card.")
        end if
        let title = text_of(pack.names, value_at(pack.catalogue.atom_title, row))
        let (placed, grown) = apply(page, Operation.PlaceMolecule(PlaceRequest {
            cell: plan.cell_id, molecule: molecule, card_id: card, title: title,
            at: Rect { x: none_index, y: none_index, width: none_index, height: none_index },
            index: none_index, region: ""
        }), names)
        if not placed.ok then return Result.Error(placed.reason) end if
        let (added, result) = apply(placed.page, Operation.AddAtom(AtomRequest {
            molecule: molecule, atom_id: atom, atom_type: key, index: none_index
        }), grown)
        if not added.ok then return Result.Error(added.reason) end if
        page = added.page
        names = result
        i = i + 1
    end for
    if not check(page) then return Result.Error("Invalid Lambda placement.") end if
    return Result.Ok(lambda_layout { page: page, names: names })
end fn
