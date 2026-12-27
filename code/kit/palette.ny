# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module dimension_palette

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.nildata
import anomalous.application
import anomalous.desk
import anomalous.reactor

fn fail(reason: text) -> i32
    write_error("dimension: " + reason + "\n")
    return 1
end fn

# Preview a declaration in an empty catalogue. The display-only inputs
# are deliberately separate from the host's verified installation data.
fn main() -> i32
    let input = read_text(arg(0))
    if input.is_error() then return fail("Unable to read the application declaration") end if
    let checked = open_application(input.unwrap())
    if checked.is_error() then return fail(checked.unwrap_error()) end if
    let app = checked.unwrap()
    let edition = reactor_package {
        package_id: text_value(object_get(app, "id").unwrap().unwrap()).unwrap(),
        package_version: text_value(object_get(app, "version").unwrap().unwrap()).unwrap(),
        generation: "preview", declaration: input.unwrap()
    }
    let catalogue = open_catalogue()
    let added = register_application(catalogue, edition)
    if added.is_error() then return fail(added.unwrap_error()) end if
    let tab = desk_tab { id: "preview", title: "Preview", application: "", package_id: "",
        view_id: "", action_id: "", action_title: "", personal: true }
    let strip = add_desk(empty_strip(), tab).unwrap()
    let desk = inspect_desk(strip, 0, 0, [], [], []).unwrap()
    let target = reactor_target { desk: desk, cell_id: "root", free_cards: 64, free_profiles: 1, unavailable: [] }
    let palette = open_palette(catalogue, target)
    for row in palette_commands(palette, arg(1))
        writeln(row.id + "  " + row.title)
    end for
    close_palette(palette)
    close_catalogue(catalogue)
    return 0
end fn
