# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.atom_presentation

import nil.std.core
import anomalous.presentation

fn check(ok: bool, why: text)
    if not ok then panic("Atom presentation failed: " + why) end if
end fn

fn box_at(x: i64, y: i64, width: i64, height: i64) -> atom_rect
    return atom_rect { x: x, y: y, width: width, height: height }
end fn

fn plain(area: atom_rect) -> atom_shape
    return atom_shape { kind: shape_kind.Rectangle, bounds: area, cut: 0 }
end fn

fn hit(surface: atom_surface, x: i64, y: i64) -> text
    match hit_test(surface, x, y).unwrap()
        atom_hit.PassThrough -> return "pass"
        atom_hit.Body -> return "body"
        atom_hit.Drag -> return "drag"
        atom_hit.Resize -> return "resize"
        atom_hit.Inert(id) -> return "inert:" + id
        atom_hit.Control(id) -> return "control:" + id
    end match
    return "invalid"
end fn

fn basic(id: text, area: atom_rect, mask: atom_shape) -> atom_surface
    let empty: array<atom_control> = []
    return atom_surface { stamp: atom_stamp { atom_id: id, generation: 9, revision: 1 },
        placement: area, paint: mask, interaction: mask, framed: true, header: Option.None,
        drag: Option.None, resize: Option.None, visible: true, controls: empty }
end fn

# Independent pixel-centre oracle for both odd and even diameters.
fn check_circle(d: i64)
    let mask = atom_shape { kind: shape_kind.Circle, bounds: box_at(-5, 9, d, d), cut: 0 }
    let mut row: i64 = 0
    while row < d do
        let span = shape_span(mask, 9 + row).unwrap()
        let dy = 2 * row + 1 - d
        let mut col: i64 = 0
        while col < d do
            let dx = 2 * col + 1 - d
            let inside = dx * dx + dy * dy <= d * d
            check(inside == (col - 5 >= span.left and col - 5 < span.right), "circle edge")
            col = col + 1
        end while
        row = row + 1
    end while
end fn

fn session(w: i64, h: i64)
    let area = box_at(11, 59, w, h)
    let cx = area.x + w / 2
    let cy = area.y + h / 2
    let mut r = w / 2 - 8
    if h < w then r = h / 2 - 8 end if
    let mask = atom_shape { kind: shape_kind.Circle, bounds: box_at(cx - r, cy - r, 2 * r, 2 * r), cut: 0 }
    let mut dial = basic("session", area, mask)
    dial.framed = false
    dial.drag = Option.Some(area)
    let edge = r * 707 / 1000
    dial.resize = Option.Some(box_at(cx + edge - 36, cy + edge - 36, 36, 36))
    let snapshot = inspect_surface(dial).unwrap()
    check(not snapshot.framed and snapshot.header.is_none(), "frameless")
    check(snapshot.placement.width == w and snapshot.paint.bounds.width == 2 * r, "logical size")
    check(hit(snapshot, area.x, area.y) == "pass", "transparent margin")
    check(hit(snapshot, cx - r, cy - r) == "pass", "square corner")
    check(hit(snapshot, cx, cy) == "drag", "dial centre")
    check(hit(snapshot, cx + edge - 1, cy + edge - 1) == "resize", "last grip pixel")
    check(hit(snapshot, cx + edge, cy + edge - 12) == "drag", "grip right exclusive")
    check(hit(snapshot, cx + edge - 12, cy + edge) == "drag", "grip bottom exclusive")
    check(hit(snapshot, cx + r, cy) == "pass", "circle right exclusive")
    let mut dy = -r
    while dy < r do
        let span = shape_span(mask, cy + dy).unwrap()
        let first = 2 * (span.left - cx) + 1
        let y2 = 2 * dy + 1
        check(first * first + y2 * y2 <= 4 * r * r, "inside dial")
        check((first - 2) * (first - 2) + y2 * y2 > 4 * r * r, "outside dial")
        check(span.left + span.right == 2 * cx, "dial symmetry")
        dy = dy + 1
    end while
end fn

fn pointer(w: i64, h: i64)
    let area = box_at(8, 56, w, h)
    let mask = atom_shape { kind: shape_kind.OpposingCuts, bounds: area, cut: 40 }
    let mut surface = basic("pointer", area, mask)
    surface.resize = Option.Some(box_at(8 + w - 36, 56 + h - 36, 36, 36))
    let mut row: i64 = 0
    while row < h do
        let span = shape_span(mask, 56 + row).unwrap()
        let mut lo: i64 = 8
        let mut hi = 8 + w
        if row < 40 then hi = hi - 40 + row end if
        if row >= h - 40 then lo = lo + 1 + row - (h - 40) end if
        check(span.left == lo and span.right == hi, "opposing scanline")
        row = row + 1
    end while
    check(hit(surface, 8 + w - 41, 56) == "body", "last top pixel")
    check(hit(surface, 8 + w - 40, 56) == "pass", "upper right cut")
    check(hit(surface, 47, 55 + h) == "pass", "lower left cut")
    check(hit(surface, 48, 55 + h) == "body", "first bottom pixel")
    check(hit(surface, 7 + w, 55 + h) == "resize", "square grip")
    # A presentation may project somewhere other than the stored placement.
    surface.placement = box_at(600, 550, 200, 180)
    surface.interaction = plain(box_at(8, 56, 75, 75))
    check(hit(surface, 8, 56) == "body" and hit(surface, 100, 60) == "pass", "projected subset")
    surface.interaction = plain(area)
    check(hit(surface, 8, 55 + h) == "pass", "paint still clips a rectangular hit request")
end fn

fn keyboard() -> atom_surface
    let area = box_at(20, 50, 320, 200)
    let mut surface = basic("keyboard", area, plain(area))
    let header = atom_header { bounds: box_at(20, 50, 320, 40), title: "Keyboard" }
    surface.header = Option.Some(header)
    surface.drag = Option.Some(header.bounds)
    surface.resize = Option.Some(box_at(300, 50, 40, 40))
    surface.controls.push(atom_control { id: "filter", title: "Find shortcuts", action_id: "keyboard.find",
        role: control_role.Search, bounds: box_at(180, 55, 150, 30), in_header: true,
        visible: true, enabled: true, focusable: true })
    surface.controls.push(atom_control { id: "result", title: "Open settings", action_id: "settings.open",
        role: control_role.Button, bounds: box_at(30, 110, 240, 30), in_header: false,
        visible: true, enabled: true, focusable: true })
    return surface
end fn

fn check_keyboard()
    let mut surface = keyboard()
    let snapshot = inspect_surface(surface).unwrap()
    let ids = focus_order(snapshot)
    check(ids.len() == 2 and ids[0] == "filter" and ids[1] == "result", "focus order")
    check(hit(snapshot, 320, 60) == "control:filter", "search before resize and drag")
    check(hit(snapshot, 339, 60) == "resize" and hit(snapshot, 30, 60) == "drag", "grips")
    check(hit(snapshot, 30, 110) == "control:result", "body control")
    let mut action = resolve_control(surface, snapshot.stamp, "filter").unwrap()
    check(action.action_id == "keyboard.find" and action.in_header, "semantic search")
    action.bounds.x = 0
    check(surface.controls[0].bounds.x == 180, "detached lookup")
    # A narrow, idle header exposes an icon with the same accessible name.
    surface.stamp.revision = 2
    surface.controls[0].role = control_role.Button
    surface.controls[0].bounds = box_at(300, 55, 30, 30)
    check(resolve_control(surface, snapshot.stamp, "filter").is_error(), "stale action")
    check(hit(surface, 200, 60) == "drag" and hit(surface, 320, 60) == "control:filter", "icon")
    check(resolve_control(surface, surface.stamp, "filter").unwrap().title == "Find shortcuts", "icon title")
    surface.controls[0].enabled = false
    check(hit(surface, 320, 60) == "inert:filter", "disabled blocks grip")
    check(resolve_control(surface, surface.stamp, "filter").is_error(), "disabled action")
    surface.controls[0].visible = false
    check(hit(surface, 320, 60) == "resize" and focus_order(surface).len() == 1, "hidden")
    check(resolve_control(surface, surface.stamp, "filter").is_error(), "hidden action")
    surface.visible = false
    check(hit(surface, 40, 120) == "pass" and focus_order(surface).len() == 0, "hidden surface")
    check(resolve_control(surface, surface.stamp, "result").is_error(), "hidden parent")
    check(hit(snapshot, 200, 60) == "control:filter" and snapshot.stamp.revision == 1, "detached capture")
end fn

fn check_refusals()
    let mut surface = keyboard()
    let old = inspect_surface(surface).unwrap().stamp
    surface.stamp.generation = 10
    check(resolve_control(surface, old, "filter").is_error(), "old mount")
    surface.stamp.generation = 9
    surface.stamp.atom_id = "other"
    check(resolve_control(surface, old, "filter").is_error(), "wrong atom")
    check(resolve_control(surface, surface.stamp, "absent").is_error(), "unknown id")
    surface.controls[1].id = "filter"
    check(inspect_surface(surface).is_error(), "duplicate ids")
    surface = keyboard()
    surface.controls[1].bounds = box_at(180, 55, 12, 12)
    check(inspect_surface(surface).is_error(), "ambiguous visibility")
    surface = keyboard()
    surface.header = Option.None
    check(inspect_surface(surface).is_error(), "absent header")
    surface = keyboard()
    surface.controls[0].bounds = box_at(30, 100, 40, 10)
    check(inspect_surface(surface).is_error(), "outside header")
    surface = keyboard()
    surface.interaction = plain(box_at(20, 50, 100, 200))
    check(focus_order(surface).len() == 0 and resolve_control(surface, surface.stamp, "filter").is_error(),
        "control clipped out of input")
    surface = keyboard()
    surface.paint = atom_shape { kind: shape_kind.OpposingCuts, bounds: surface.placement, cut: 40 }
    check(resolve_control(surface, surface.stamp, "filter").is_error(), "control clipped by corner")
    check(hit_test(surface, 320, 60).is_error(), "invalid geometry cannot pass a hit through")
    surface = keyboard()
    surface.controls[0].role = control_role.Label
    surface.controls[0].enabled = false
    surface.controls[0].focusable = false
    surface.controls[0].action_id = ""
    check(hit(surface, 320, 60) == "inert:filter" and focus_order(surface).len() == 1, "inert label")
    surface.controls[0].enabled = true
    check(inspect_surface(surface).is_error(), "actionable label")
    surface = keyboard()
    let mut i: i64 = 0
    while i < 63 do
        surface.controls.push(surface.controls[0])
        i = i + 1
    end while
    check(inspect_surface(surface).is_error(), "bounded rows")
end fn

fn check_bounds()
    let big: i64 = 9223372036854775807
    let small: i64 = -9223372036854775807 - 1
    let shape = plain(box_at(-20, -30, 40, 60))
    check(shape_span(shape, small).unwrap().left == shape_span(shape, big).unwrap().right, "external rows")
    let surface = basic("extreme", shape.bounds, shape)
    check(hit(surface, small, big) == "pass" and hit(surface, big, small) == "pass", "extreme input")
    check(shape_span(plain(box_at(big, 0, 10, 10)), 0).is_error(), "overflowing origin")
    check(shape_span(plain(box_at(0, 0, big, 10)), 0).is_error(), "overflowing size")
    check(shape_span(plain(box_at(0, 0, 0, 10)), 0).is_error(), "zero width")
    check(shape_span(atom_shape { kind: shape_kind.Circle, bounds: shape.bounds, cut: 0 }, 0).is_error(),
        "non-square circle")
    check(shape_span(atom_shape { kind: shape_kind.OpposingCuts, bounds: shape.bounds, cut: big }, 0).is_error(),
        "overflowing cut")
    let large = atom_shape { kind: shape_kind.Circle, bounds: box_at(0, 0, 1048576, 1048576), cut: 0 }
    check(shape_span(large, 524288).unwrap().right == 1048576, "bounded large circle")
end fn

fn main() -> i64
    check_bounds()
    for d in [1, 2, 3, 4, 7, 16, 31, 48]
        check_circle(d)
    end for
    session(235, 230)
    session(301, 431)
    pointer(235, 230)
    pointer(1008, 656)
    check_keyboard()
    check_refusals()
    println("Atom presentation checks passed.")
    return 0
end fn
