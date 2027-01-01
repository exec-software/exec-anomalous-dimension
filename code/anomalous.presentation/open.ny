# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.presentation

import nil.std.core
import nil.std.text

# All geometry uses integer pixels in one host-selected coordinate space.
# Rectangles and spans exclude their right and bottom edges.
pub struct atom_rect
    x: i64
    y: i64
    width: i64
    height: i64
end struct

pub struct atom_span
    left: i64
    right: i64
end struct

pub enum shape_kind
    Rectangle
    Circle
    OpposingCuts
end enum

pub struct atom_shape
    kind: shape_kind
    bounds: atom_rect
    cut: i64
end struct

pub struct atom_stamp
    atom_id: text
    generation: i64
    revision: i64
end struct

pub struct atom_header
    bounds: atom_rect
    title: text
end struct

pub enum control_role
    Button
    Search
    Label
end enum

pub struct atom_control
    id: text
    title: text
    action_id: text
    role: control_role
    bounds: atom_rect
    in_header: bool
    visible: bool
    enabled: bool
    focusable: bool
end struct

pub struct atom_surface
    stamp: atom_stamp
    placement: atom_rect
    paint: atom_shape
    interaction: atom_shape
    framed: bool
    header: Option<atom_header>
    drag: Option<atom_rect>
    resize: Option<atom_rect>
    visible: bool
    controls: array<atom_control>
end struct

pub enum atom_hit
    PassThrough
    Body
    Drag
    Resize
    Inert(text)
    Control(text)
end enum

# Bound every operand before addition, subtraction or a squared distance.
# Pointers and requested scanlines can still use any i64.
fn rectangle_ok(r: atom_rect) -> bool
    return r.x >= -1073741824 and r.x <= 1073741824 and
        r.y >= -1073741824 and r.y <= 1073741824 and
        r.width > 0 and r.width <= 1048576 and r.height > 0 and r.height <= 1048576
end fn

fn shape_ok(shape: atom_shape) -> bool
    let r = shape.bounds
    if not rectangle_ok(r) then return false end if
    match shape.kind
        shape_kind.Rectangle -> return shape.cut == 0
        shape_kind.Circle -> return shape.cut == 0 and r.width == r.height
        shape_kind.OpposingCuts -> return shape.cut > 0 and shape.cut <= 40 and
            shape.cut * 2 <= r.width and shape.cut * 2 <= r.height
    end match
    return false
end fn

fn row_span(shape: atom_shape, y: i64) -> atom_span
    let r = shape.bounds
    if y < r.y or y >= r.y + r.height then return atom_span { left: 0, right: 0 } end if
    let row = y - r.y
    let mut left = r.x
    let mut right = r.x + r.width
    match shape.kind
        shape_kind.Rectangle -> return atom_span { left: left, right: right }
        shape_kind.OpposingCuts ->
            let bottom = r.height - 1 - row
            if bottom < shape.cut then left = left + shape.cut - bottom end if
            if row < shape.cut then right = right - shape.cut + row end if
        shape_kind.Circle ->
            # Pixel centres in doubled coordinates. Find the first pixel
            # on the left half, then reflect it. At most 20 iterations.
            let dy = 2 * row + 1 - r.height
            let limit = r.width * r.width - dy * dy
            let mut lo: i64 = 0
            let mut hi = r.width / 2
            while lo < hi do
                let mid = (lo + hi) / 2
                let dx = 2 * mid + 1 - r.width
                if dx * dx <= limit then hi = mid else lo = mid + 1 end if
            end while
            left = left + lo
            right = right - lo
    end match
    return atom_span { left: left, right: right }
end fn

pub fn shape_span(shape: atom_shape, y: i64) -> Result<atom_span, text>
    if not shape_ok(shape) then return Result.Error("Invalid atom shape.") end if
    return Result.Ok(row_span(shape, y))
end fn

fn contains_point(shape: atom_shape, x: i64, y: i64) -> bool
    let span = row_span(shape, y)
    return x >= span.left and x < span.right
end fn

fn in_rect(r: atom_rect, x: i64, y: i64) -> bool
    return x >= r.x and x < r.x + r.width and y >= r.y and y < r.y + r.height
end fn

fn encloses(r: atom_rect, child: atom_rect) -> bool
    return child.x >= r.x and child.y >= r.y and
        child.x + child.width <= r.x + r.width and child.y + child.height <= r.y + r.height
end fn

# All three shapes are convex. The spans at the first and last rows
# suffice to prove that every pixel centre of a control is present.
fn fits(shape: atom_shape, area: atom_rect) -> bool
    let first = row_span(shape, area.y)
    let last = row_span(shape, area.y + area.height - 1)
    return area.x >= first.left and area.x + area.width <= first.right and
        area.x >= last.left and area.x + area.width <= last.right
end fn

fn overlaps(a: atom_rect, b: atom_rect) -> bool
    return a.x < b.x + b.width and b.x < a.x + a.width and
        a.y < b.y + b.height and b.y < a.y + a.height
end fn

fn valid_name(value: text, limit: i64, identifier: bool) -> bool
    if value.len() > limit or is_blank(value) then return false end if
    let mut i: i64 = 0
    while i < value.len() do
        let part = byte_at(value, i)
        if part < 32 or part == 127 then return false end if
        if identifier and (part == 32 or part > 126) then return false end if
        i = i + 1
    end while
    return true
end fn

fn valid_control(surface: atom_surface, item: atom_control) -> bool
    if not valid_name(item.id, 128, true) or not valid_name(item.title, 512, false)
        or not rectangle_ok(item.bounds) then return false end if
    if item.in_header then
        if surface.header.is_none() then return false end if
        if not encloses(surface.header.unwrap().bounds, item.bounds) then return false end if
    end if
    if item.visible and (not fits(surface.paint, item.bounds) or
        not fits(surface.interaction, item.bounds)) then return false end if
    match item.role
        control_role.Label -> return not item.enabled and not item.focusable and item.action_id == ""
        control_role.Button -> return valid_name(item.action_id, 128, true)
        control_role.Search -> return item.focusable and valid_name(item.action_id, 128, true)
    end match
    return false
end fn

fn valid_surface(surface: atom_surface) -> bool
    if surface.controls.len() > 64 or not valid_name(surface.stamp.atom_id, 128, true)
        or surface.stamp.generation <= 0 or surface.stamp.revision < 0
        or not rectangle_ok(surface.placement) or not shape_ok(surface.paint)
        or not shape_ok(surface.interaction) then return false end if
    if surface.header.is_some() then
        let header = surface.header.unwrap()
        if not valid_name(header.title, 512, false) or not rectangle_ok(header.bounds)
            or not encloses(surface.paint.bounds, header.bounds) then return false end if
    end if
    if surface.drag.is_some() and not rectangle_ok(surface.drag.unwrap()) then return false end if
    if surface.resize.is_some() and not rectangle_ok(surface.resize.unwrap()) then return false end if
    let mut i: i64 = 0
    for item in surface.controls
        if not valid_control(surface, item) then return false end if
        let mut j: i64 = 0
        while j < i do
            let earlier = surface.controls[j]
            if earlier.id == item.id then return false end if
            if earlier.visible and item.visible and overlaps(earlier.bounds, item.bounds) then return false end if
            j = j + 1
        end while
        i = i + 1
    end for
    return true
end fn

fn copy_rect(r: atom_rect) -> atom_rect
    return atom_rect { x: r.x, y: r.y, width: r.width, height: r.height }
end fn

fn copy_shape(shape: atom_shape) -> atom_shape
    return atom_shape { kind: shape.kind, bounds: copy_rect(shape.bounds), cut: shape.cut }
end fn

fn copy_optional(rect: Option<atom_rect>) -> Option<atom_rect>
    if rect.is_none() then return Option.None end if
    return Option.Some(copy_rect(rect.unwrap()))
end fn

fn copy_control(item: atom_control) -> atom_control
    return atom_control { id: item.id, title: item.title, action_id: item.action_id, role: item.role,
        bounds: copy_rect(item.bounds), in_header: item.in_header, visible: item.visible,
        enabled: item.enabled, focusable: item.focusable }
end fn

# Detach every nested record and array. The live host keeps its own copy.
pub fn inspect_surface(surface: atom_surface) -> Result<atom_surface, text>
    if not valid_surface(surface) then return Result.Error("Invalid atom presentation.") end if
    let key = surface.stamp
    let stamp = atom_stamp { atom_id: key.atom_id, generation: key.generation, revision: key.revision }
    let mut header: Option<atom_header> = Option.None
    if surface.header.is_some() then
        let row = surface.header.unwrap()
        header = Option.Some(atom_header { bounds: copy_rect(row.bounds), title: row.title })
    end if
    let controls: array<atom_control> = []
    for item in surface.controls
        controls.push(copy_control(item))
    end for
    return Result.Ok(atom_surface { stamp: stamp, placement: copy_rect(surface.placement),
        paint: copy_shape(surface.paint), interaction: copy_shape(surface.interaction),
        framed: surface.framed, header: header, drag: copy_optional(surface.drag),
        resize: copy_optional(surface.resize), visible: surface.visible, controls: controls })
end fn

# Only PassThrough invites a lower layer to handle the point. A disabled
# control consumes its region even when the same pixels are draggable.
pub fn hit_test(surface: atom_surface, x: i64, y: i64) -> Result<atom_hit, text>
    if not valid_surface(surface) then return Result.Error("Invalid atom presentation.") end if
    if not surface.visible or not contains_point(surface.paint, x, y)
        or not contains_point(surface.interaction, x, y) then return Result.Ok(atom_hit.PassThrough) end if
    for item in surface.controls
        if item.visible and in_rect(item.bounds, x, y) then
            if not item.enabled then return Result.Ok(atom_hit.Inert(item.id)) end if
            return Result.Ok(atom_hit.Control(item.id))
        end if
    end for
    if surface.resize.is_some() and in_rect(surface.resize.unwrap(), x, y) then return Result.Ok(atom_hit.Resize) end if
    if surface.drag.is_some() and in_rect(surface.drag.unwrap(), x, y) then return Result.Ok(atom_hit.Drag) end if
    return Result.Ok(atom_hit.Body)
end fn

pub fn focus_order(surface: atom_surface) -> array<text>
    let order: array<text> = []
    if not valid_surface(surface) or not surface.visible then return order end if
    for item in surface.controls
        if item.visible and item.enabled and item.focusable then order.push(item.id) end if
    end for
    return order
end fn

# A semantic lookup on the current host snapshot. It never grants, executes,
# authenticates or consumes an action on behalf of a client.
pub fn resolve_control(current: atom_surface, stamp: atom_stamp, id: text) -> Result<atom_control, text>
    if not valid_surface(current) or not current.visible or id.len() > 128
        or stamp.atom_id.len() > 128 or current.stamp.atom_id != stamp.atom_id
        or current.stamp.generation != stamp.generation or current.stamp.revision != stamp.revision then
        return Result.Error("Stale or unavailable atom presentation.")
    end if
    for item in current.controls
        if item.id == id and item.visible and item.enabled then return Result.Ok(copy_control(item)) end if
    end for
    return Result.Error("Control unavailable.")
end fn
