# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.atom_presentation

import nil.std.core
import anomalous.presentation

fn region(x: i64, y: i64, w: i64, h: i64) -> atom_rect
    return atom_rect { x: x, y: y, width: w, height: h }
end fn

fn main() -> i64
    # The stored footprint remains rectangular even when the dial leaves
    # a margin. The host supplies the live mount generation and revision.
    let area = region(100, 60, 300, 240)
    let circle = atom_shape { kind: shape_kind.Circle, bounds: region(138, 68, 224, 224), cut: 0 }
    let empty: array<atom_control> = []
    let session = atom_surface {
        stamp: atom_stamp { atom_id: "session", generation: 1, revision: 2 },
        placement: area, paint: circle, interaction: circle, framed: false, header: Option.None,
        drag: Option.Some(area), resize: Option.Some(region(293, 223, 36, 36)), visible: true, controls: empty
    }
    match hit_test(session, 140, 70).unwrap()
        atom_hit.PassThrough -> {}
        _ -> return 1
    end match

    let pointer = atom_shape { kind: shape_kind.OpposingCuts, bounds: area, cut: 40 }
    let top = shape_span(pointer, 60).unwrap()
    if top.left != 100 or top.right != 360 then return 2 end if

    let panel = atom_shape { kind: shape_kind.Rectangle, bounds: area, cut: 0 }
    let bar = atom_header { title: "Keyboard", bounds: region(100, 60, 300, 40) }
    let search = atom_control { id: "search", title: "Find a shortcut", role: control_role.Search,
        action_id: "keyboard.find", bounds: region(250, 64, 140, 32), in_header: true,
        visible: true, enabled: true, focusable: true }
    let keyboard = inspect_surface(atom_surface {
        stamp: atom_stamp { atom_id: "keyboard", generation: 3, revision: 7 },
        placement: area, paint: panel, interaction: panel, framed: true, header: Option.Some(bar),
        drag: Option.Some(bar.bounds), resize: Option.None, visible: true, controls: [search]
    }).unwrap()
    let order = focus_order(keyboard)
    if order.len() != 1 then return 3 end if
    let current = resolve_control(keyboard, keyboard.stamp, order[0]).unwrap()
    if current.action_id != "keyboard.find" then return 4 end if
    println("Atom presentation ready.")
    return 0
end fn
