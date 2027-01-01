# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.tutor

import nil.std.core
import nil.std.text

pub struct tutor_step
    id: text
    version: i64
    action_id: text
    instruction: text
end struct

pub struct tutor_guide
    id: text
    version: i64
    title: text
    steps: array<tutor_step>
end struct

pub struct tutor_listing
    id: text
    version: i64
    title: text
    step_count: i64
end struct

# A new generation identifies every sealed host session. The host never
# reuses a generation, even if the person and the login remain the same.
pub struct tutor_session
    principal_id: text
    session_id: text
    generation: i64
end struct

pub struct tutor_ticket
    generation: i64
    sequence: i64
end struct

pub struct tutor_progress
    ticket: tutor_ticket
    phase: text
    guide_id: text
    guide_version: i64
    completed: i64
    total: i64
    step_id: text
    step_version: i64
    action_id: text
    instruction: text
end struct

# The host resolves the current control from its live semantic registry.
pub struct tutor_control
    principal_id: text
    session_id: text
    action_id: text
    instance_id: text
    instance_generation: i64
    revision: i64
    visible: bool
    enabled: bool
end struct

# Supplied only by the trusted input dispatcher after an actual user action.
# An agent suggestion never supplies an activation or its origin.
pub struct tutor_activation
    ticket: tutor_ticket
    principal_id: text
    session_id: text
    origin: text
    action_id: text
    instance_id: text
    instance_generation: i64
    revision: i64
end struct

# Keep this class in one trusted host. All aliases observe cancellation,
# replacement and completion. Only detached snapshots cross the boundary.
pub class tutor_library
    principal_id: text
    session_id: text
    generation: i64
    guides: array<tutor_guide>
    sequence: i64
    guide_index: i64
    step_index: i64
    phase: text
    instance_id: text
    instance_generation: i64
    revision: i64
end class

pub struct tutor_seal
    status: text
    library: tutor_library
end struct

fn tutor_id(value: text) -> bool
    if value.len() < 1 or value.len() > 128 then return false end if
    let mut i: i64 = 0
    while i < value.len()
        let b = byte_at(value, i)
        let letter = (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
        let separator = i > 0 and (b == 45 or b == 46 or b == 58 or b == 95)
        if not letter and not separator and (b < 48 or b > 57) then return false end if
        i = i + 1
    end while
    return true
end fn

# Literal, single-line UTF-8. Refuse controls, overlong encodings, surrogate
# code points and incomplete scalars before a host renders a prompt.
fn tutor_label(value: text, limit: i64) -> bool
    if value.len() == 0 or value.len() > limit or is_blank(value) then return false end if
    let mut i: i64 = 0
    while i < value.len()
        let b = byte_at(value, i)
        i = i + 1
        if b < 32 or b == 127 then return false end if
        if b >= 128 then
            if b < 194 or b > 244 or i == value.len() then return false end if
            let first = byte_at(value, i)
            if (b == 194 and first < 160) or (b == 224 and first < 160) or
               (b == 237 and first >= 160) or (b == 240 and first < 144) or
               (b == 244 and first >= 144) then return false end if
            if b == 226 and first == 128 and i + 1 < value.len() then
                let last = byte_at(value, i + 1)
                if last == 168 or last == 169 then return false end if
            end if
            let mut extra: i64 = 1
            if b >= 224 then extra = 2 end if
            if b >= 240 then extra = 3 end if
            if extra > value.len() - i then return false end if
            while extra > 0
                let next_byte = byte_at(value, i)
                if next_byte < 128 or next_byte > 191 then return false end if
                i = i + 1
                extra = extra - 1
            end while
        end if
    end while
    return true
end fn

fn tutor_refused(reason: text) -> tutor_seal
    let empty: array<tutor_guide> = []
    let inert = tutor_library { principal_id: "", session_id: "", generation: 0, guides: empty,
        sequence: 0, guide_index: 0, step_index: 0, phase: "retired",
        instance_id: "", instance_generation: 0, revision: 0 }
    return tutor_seal { status: reason, library: inert }
end fn

fn tutor_registered(actions: array<text>, id: text) -> bool
    for item in actions
        if item == id then return true end if
    end for
    return false
end fn

# The host vouches for the registry and authors the instructional text.
# There is one current edition per guide ID and one ID per ordered step.
pub fn seal_tutor_library(current: tutor_session, actions: array<text>,
                          guides: array<tutor_guide>) -> tutor_seal
    if current.generation <= 0 or not tutor_id(current.principal_id) or not tutor_id(current.session_id) then
        return tutor_refused("invalid_session")
    end if
    if actions.len() == 0 or actions.len() > 256 or guides.len() == 0 or guides.len() > 32 then
        return tutor_refused("invalid_size")
    end if
    let mut registered: array<text> = []
    for action in actions
        if not tutor_id(action) or tutor_registered(registered, action) then return tutor_refused("invalid_action") end if
        registered.push(action)
    end for
    let mut copied: array<tutor_guide> = []
    for guide in guides
        if not tutor_id(guide.id) or guide.version <= 0 or not tutor_label(guide.title, 128) or
           guide.steps.len() == 0 or guide.steps.len() > 32 then return tutor_refused("invalid_guide") end if
        for prior in copied
            if prior.id == guide.id then return tutor_refused("duplicate_guide") end if
        end for
        let mut steps: array<tutor_step> = []
        for step in guide.steps
            if not tutor_id(step.id) or step.version <= 0 or not tutor_id(step.action_id) or
               not tutor_label(step.instruction, 512) then return tutor_refused("invalid_step") end if
            if not tutor_registered(registered, step.action_id) then return tutor_refused("unknown_action") end if
            for earlier in steps
                if earlier.id == step.id then return tutor_refused("duplicate_step") end if
            end for
            steps.push(tutor_step { id: step.id, version: step.version,
                action_id: step.action_id, instruction: step.instruction })
        end for
        copied.push(tutor_guide { id: guide.id, version: guide.version, title: guide.title, steps: steps })
    end for
    let library = tutor_library { principal_id: current.principal_id, session_id: current.session_id,
        generation: current.generation, guides: copied, sequence: 0, guide_index: 0, step_index: 0, phase: "idle",
        instance_id: "", instance_generation: 0, revision: 0 }
    return tutor_seal { status: "sealed", library: library }
end fn

pub fn tutor_catalog(library: tutor_library) -> array<tutor_listing>
    let mut result: array<tutor_listing> = []
    if library.phase == "retired" then return result end if
    for guide in library.guides
        result.push(tutor_listing { id: guide.id, version: guide.version, title: guide.title, step_count: guide.steps.len() })
    end for
    return result
end fn

pub fn retire_tutor_library(library: tutor_library) -> bool
    if library.phase == "retired" then return false end if
    library.phase = "retired"
    library.instance_id = ""
    library.instance_generation = 0
    library.revision = 0
    return true
end fn

fn tutor_advance(library: tutor_library, phase: text) -> bool
    if library.sequence < 0 or library.sequence == 9223372036854775807 then
        retire_tutor_library(library)
        return false
    end if
    library.sequence = library.sequence + 1
    library.phase = phase
    library.instance_id = ""
    library.instance_generation = 0
    library.revision = 0
    return true
end fn

fn tutor_active(library: tutor_library) -> bool
    return library.phase == "waiting" or library.phase == "shown"
end fn

fn tutor_current(library: tutor_library, ticket: tutor_ticket) -> bool
    return tutor_active(library) and ticket.generation == library.generation and ticket.sequence == library.sequence
end fn

fn tutor_snapshot(library: tutor_library, disclose: bool) -> tutor_progress
    let guide = library.guides[library.guide_index]
    let ticket = tutor_ticket { generation: library.generation, sequence: library.sequence }
    let view = tutor_progress { ticket: ticket, phase: library.phase,
        guide_id: guide.id, guide_version: guide.version, completed: library.step_index,
        total: guide.steps.len(), step_id: "", step_version: 0, action_id: "", instruction: "" }
    if tutor_active(library) then
        let step = guide.steps[library.step_index]
        view.step_id = step.id
        view.step_version = step.version
        view.action_id = step.action_id
        if disclose and library.phase == "shown" then view.instruction = step.instruction end if
    end if
    return view
end fn

fn tutor_session_matches(library: tutor_library, current: tutor_session) -> bool
    return current.generation == library.generation and current.session_id == library.session_id and
        current.principal_id == library.principal_id
end fn

# The only suggestion payload is an ID and edition. Requesting a guide
# neither chooses an instance nor performs or authorizes any action.
pub fn request_tutor(library: tutor_library, current: tutor_session,
                     guide_id: text, version: i64) -> Result<tutor_progress, text>
    if library.phase == "retired" then return Result.Error("retired") end if
    if not tutor_session_matches(library, current) then return Result.Error("wrong_session") end if
    if tutor_active(library) then return Result.Error("busy") end if
    if not tutor_id(guide_id) or version <= 0 then return Result.Error("unknown_guide") end if
    let mut index: i64 = 0
    for guide in library.guides
        if guide.id == guide_id and guide.version == version then
            if not tutor_advance(library, "waiting") then return Result.Error("retired") end if
            library.guide_index = index
            library.step_index = 0
            return Result.Ok(tutor_snapshot(library, false))
        end if
        index = index + 1
    end for
    return Result.Error("unknown_guide")
end fn

# Read progress for the host without disclosing stale instructions.
pub fn tutor_prompt(library: tutor_library) -> Result<tutor_progress, text>
    if library.phase == "retired" or library.phase == "idle" then return Result.Error("inactive") end if
    return Result.Ok(tutor_snapshot(library, false))
end fn

fn tutor_matches(library: tutor_library, control: tutor_control) -> bool
    if not control.enabled or not control.visible or control.instance_generation <= 0 or control.revision < 0 or
       control.principal_id != library.principal_id or control.session_id != library.session_id or
       not tutor_id(control.instance_id) then return false end if
    let guide = library.guides[library.guide_index]
    if control.action_id != guide.steps[library.step_index].action_id then return false end if
    return library.phase == "waiting" or
        (control.instance_id == library.instance_id and control.instance_generation == library.instance_generation and
         control.revision == library.revision)
end fn

# Call again on every change to the displayed control. A changed binding
# first withdraws the old prompt. Showing a new instance takes a fresh ticket.
pub fn present_tutor_step(library: tutor_library, ticket: tutor_ticket,
                          control: tutor_control) -> Result<tutor_progress, text>
    if not tutor_current(library, ticket) then return Result.Error("stale_prompt") end if
    if not tutor_matches(library, control) then
        if library.phase == "shown" then tutor_advance(library, "waiting") end if
        return Result.Error("unavailable")
    end if
    if library.phase == "waiting" then
        if not tutor_advance(library, "shown") then return Result.Error("retired") end if
        library.instance_id = control.instance_id
        library.instance_generation = control.instance_generation
        library.revision = control.revision
    end if
    return Result.Ok(tutor_snapshot(library, true))
end fn

# A current attempt spends the presentation even when validation fails.
# An older ticket cannot withdraw a new prompt or complete another step.
pub fn complete_tutor_step(library: tutor_library, control: tutor_control,
                           event: tutor_activation) -> Result<tutor_progress, text>
    if library.phase != "shown" or not tutor_current(library, event.ticket) then
        return Result.Error("stale_prompt")
    end if
    if not tutor_matches(library, control) or event.origin != "person" or
       event.principal_id != library.principal_id or event.session_id != library.session_id or
       event.action_id != control.action_id or event.instance_id != library.instance_id or
       event.instance_generation != library.instance_generation or event.revision != library.revision then
        tutor_advance(library, "waiting")
        return Result.Error("unverified_activation")
    end if
    let guide = library.guides[library.guide_index]
    let mut phase = "waiting"
    if library.step_index + 1 == guide.steps.len() then phase = "complete" end if
    if not tutor_advance(library, phase) then return Result.Error("retired") end if
    library.step_index = library.step_index + 1
    return Result.Ok(tutor_snapshot(library, false))
end fn

pub fn cancel_tutor(library: tutor_library, ticket: tutor_ticket,
                    current: tutor_session) -> Result<tutor_progress, text>
    if not tutor_current(library, ticket) then return Result.Error("stale_prompt") end if
    if not tutor_session_matches(library, current) then return Result.Error("wrong_session") end if
    if not tutor_advance(library, "cancelled") then return Result.Error("retired") end if
    return Result.Ok(tutor_snapshot(library, false))
end fn
