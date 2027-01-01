# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.tutor

import nil.std.core
import nil.std.text
import anomalous.tutor

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn session(person: text, login: text, generation: i64) -> tutor_session
    return tutor_session { principal_id: person, session_id: login, generation: generation }
end fn

fn current_user() -> tutor_session
    return session("ada", "login-1", 7)
end fn

fn first() -> tutor_step
    return tutor_step { id: "open", version: 2, action_id: "book.open", instruction: "Choose Café." }
end fn

fn book() -> tutor_guide
    let second = tutor_step { id: "save", version: 5, action_id: "book.save", instruction: "Save your work." }
    let steps: array<tutor_step> = [first(), second]
    return tutor_guide { id: "book", version: 4, title: "First book", steps: steps }
end fn

fn seal(guide: tutor_guide) -> tutor_seal
    return seal_tutor_library(current_user(), ["book.open", "book.save"], [guide])
end fn

fn target() -> tutor_control
    return tutor_control { principal_id: "ada", session_id: "login-1",
        action_id: "book.open", instance_id: "panel-3", instance_generation: 2, revision: 8, visible: true, enabled: true }
end fn

fn activation(ticket: tutor_ticket, control: tutor_control) -> tutor_activation
    return tutor_activation { ticket: ticket, principal_id: control.principal_id,
        session_id: control.session_id, origin: "person", action_id: control.action_id,
        instance_id: control.instance_id, instance_generation: control.instance_generation, revision: control.revision }
end fn

fn repeat_label(count: i64) -> text
    let mut value = ""
    let mut index: i64 = 0
    while index < count
        value = value + "x"
        index = index + 1
    end while
    return value
end fn

fn refused_catalogs()
    let base = book()
    let actions: array<text> = ["book.open", "book.save"]
    let denied = seal_tutor_library(session("ada", "login", 0), actions, [base])
    require(denied.status == "invalid_session" and tutor_catalog(denied.library).len() == 0, "inert library")
    require(request_tutor(denied.library, current_user(), "book", 4).is_error(), "refused seal")
    require(seal_tutor_library(session("../a", "login", 1), actions, [base]).status == "invalid_session", "identity")
    require(seal_tutor_library(session("a", "login", 1), actions, [base, base]).status == "duplicate_guide", "guide IDs")
    require(seal_tutor_library(session("a", "login", 1), ["book.open", "book.open"], [base]).status == "invalid_action", "action IDs")
    require(seal_tutor_library(session("a", "login", 1), ["book.open"], [base]).status == "unknown_action", "registered action")
    let none: array<tutor_step> = []
    base.steps = none
    require(seal(base).status == "invalid_guide", "missing steps")
    base.steps = [first(), first()]
    require(seal(base).status == "duplicate_step", "step IDs")
    let step = first()
    base.steps = [step]
    step.version = 0
    require(seal(base).status == "invalid_step", "step edition")
    step.version = 1
    step.instruction = "   "
    require(seal(base).status == "invalid_step", "blank instruction")
    step.instruction = "first\nsecond"
    require(seal(base).status == "invalid_step", "control character")
    let split: array<u8> = [226 as u8, 128 as u8, 168 as u8]
    step.instruction = "a" + from_bytes(split) + "b"
    require(seal(base).status == "invalid_step", "Unicode line separator")
    step.instruction = repeat_label(513)
    require(seal(base).status == "invalid_step", "large instruction")
    step.instruction = repeat_label(512)
    require(seal(base).status == "sealed", "exact instruction bound")
    step.action_id = "run(/bin/sh)"
    require(seal(base).status == "invalid_step", "command as action")
    step.action_id = "book.open"
    base.version = 0
    require(seal(base).status == "invalid_guide", "guide edition")
    base.version = 1
    base.title = repeat_label(129)
    require(seal(base).status == "invalid_guide", "large title")
    base.title = "test"
    let mut steps: array<tutor_step> = []
    let mut i: i64 = 0
    while i < 33
        steps.push(first())
        i = i + 1
    end while
    base.steps = steps
    require(seal(base).status == "invalid_guide", "step count bound")
end fn

fn detached_and_ordered()
    let source = book()
    let raw_step = source.steps[0]
    let sealed = seal(source)
    require(sealed.status == "sealed", "seal")
    let library = sealed.library
    let alias = library
    let cards = tutor_catalog(library)
    require(cards.len() == 1 and cards[0].id == "book" and cards[0].step_count == 2, "discover")
    let card = cards[0]
    card.title = "forged"
    source.id = "replaced"
    source.title = "other title"
    raw_step.action_id = "book.save"
    raw_step.instruction = "other prompt"
    require(tutor_catalog(library)[0].title == "First book", "detached listings")
    require(tutor_prompt(library).is_error(), "no idle prompt")
    require(request_tutor(library, current_user(), "replaced", 4).is_error(), "unknown guide")
    require(request_tutor(library, current_user(), "book", 3).is_error(), "stale version")
    require(request_tutor(library, session("eve", "login-1", 7), "book", 4).is_error(), "wrong user request")
    require(request_tutor(library, session("ada", "login-2", 7), "book", 4).is_error(), "wrong login request")
    require(request_tutor(library, session("ada", "login-1", 8), "book", 4).is_error(), "stale request generation")
    let waiting = request_tutor(library, current_user(), "book", 4).unwrap()
    require(waiting.phase == "waiting" and waiting.action_id == "book.open" and waiting.instruction == "", "no premature prompt")
    require(waiting.step_id == "open" and waiting.step_version == 2 and waiting.guide_version == 4, "edition")
    require(request_tutor(alias, current_user(), "book", 4).is_error(), "no replacement by request")
    let control = target()
    let shown = present_tutor_step(alias, waiting.ticket, control).unwrap()
    require(shown.phase == "shown" and shown.instruction == "Choose Café.", "exact instruction")
    require(shown.ticket.sequence != waiting.ticket.sequence, "bound ticket")
    require(complete_tutor_step(library, control, activation(waiting.ticket, control)).is_error(), "no prearmed activation")
    require(tutor_prompt(library).unwrap().instruction == "", "readback never renders stale instructions")
    let before = shown.ticket.sequence
    shown.ticket.sequence = 0
    shown.instruction = "changed"
    let fresh = tutor_prompt(library).unwrap()
    let stable = present_tutor_step(library, fresh.ticket, control).unwrap()
    require(stable.ticket.sequence == before and stable.instruction == "Choose Café.", "detached ticket and prompt")
    let event = activation(stable.ticket, control)
    let next = complete_tutor_step(library, control, event).unwrap()
    require(next.phase == "waiting" and next.completed == 1 and next.total == 2, "one completion")
    require(next.action_id == "book.save" and next.step_version == 5 and next.instruction == "", "ordered")
    require(complete_tutor_step(alias, control, event).is_error(), "one activation")
    require(present_tutor_step(library, next.ticket, control).is_error(), "wrong live action")
    control.action_id = "book.save"
    let final_step = present_tutor_step(library, next.ticket, control).unwrap()
    require(complete_tutor_step(library, control, event).is_error(), "earlier event cannot spend a later prompt")
    let finish = activation(final_step.ticket, control)
    let done = complete_tutor_step(library, control, finish).unwrap()
    require(done.phase == "complete" and done.completed == 2 and done.step_id == "" and done.instruction == "", "done")
    require(complete_tutor_step(alias, control, finish).is_error(), "terminal replay")
    require(cancel_tutor(alias, done.ticket, current_user()).is_error(), "cannot cancel terminal guide")
    let again = request_tutor(library, current_user(), "book", 4).unwrap()
    require(again.completed == 0 and again.ticket.sequence > done.ticket.sequence, "fresh run")
    require(cancel_tutor(alias, waiting.ticket, current_user()).is_error(), "stale cancellation")
    require(cancel_tutor(alias, again.ticket, session("eve", "login-1", 7)).is_error(), "wrong-user cancellation")
    require(cancel_tutor(alias, again.ticket, session("ada", "login-2", 7)).is_error(), "wrong-login cancellation")
    require(cancel_tutor(alias, again.ticket, current_user()).unwrap().phase == "cancelled", "cancel")
    require(tutor_prompt(library).unwrap().phase == "cancelled", "alias cancellation")
end fn

fn reject_control(which: i64)
    let library = seal(book()).library
    let waiting = request_tutor(library, current_user(), "book", 4).unwrap()
    let invalid = target()
    if which == 1 then invalid.visible = false end if
    if which == 2 then invalid.enabled = false end if
    if which == 3 then invalid.principal_id = "eve" end if
    if which == 4 then invalid.session_id = "other" end if
    if which == 5 then invalid.revision = -1 end if
    if which == 6 then invalid.instance_id = "" end if
    if which == 7 then invalid.action_id = "book.save" end if
    if which == 8 then invalid.instance_generation = 0 end if
    require(present_tutor_step(library, waiting.ticket, invalid).is_error(), "unavailable control")
    let control = target()
    let shown = present_tutor_step(library, waiting.ticket, control).unwrap()
    let event = activation(shown.ticket, control)
    require(complete_tutor_step(library, invalid, event).is_error(), "check current control again")
    require(complete_tutor_step(library, control, event).is_error(), "stale after unavailable")
    let current = tutor_prompt(library).unwrap()
    require(current.phase == "waiting" and current.completed == 0, "retain uncompleted step")
end fn

fn reject_event(which: i64)
    let library = seal(book()).library
    let waiting = request_tutor(library, current_user(), "book", 4).unwrap()
    let control = target()
    let shown = present_tutor_step(library, waiting.ticket, control).unwrap()
    let invalid = activation(shown.ticket, control)
    if which == 1 then invalid.origin = "agent" end if
    if which == 2 then invalid.origin = "automation" end if
    if which == 3 then invalid.principal_id = "eve" end if
    if which == 4 then invalid.session_id = "login-2" end if
    if which == 5 then invalid.action_id = "book.save" end if
    if which == 6 then invalid.instance_id = "replacement" end if
    if which == 7 then invalid.revision = 9 end if
    if which == 8 then invalid.instance_generation = 3 end if
    require(complete_tutor_step(library, control, invalid).is_error(), "unverified activation")
    require(complete_tutor_step(library, control, activation(shown.ticket, control)).is_error(), "spent presentation")
    require(tutor_prompt(library).unwrap().completed == 0, "no hidden advance")
end fn

fn remount()
    let library = seal(book()).library
    let request = request_tutor(library, current_user(), "book", 4).unwrap()
    let control = target()
    control.revision = 0
    let initial = present_tutor_step(library, request.ticket, control).unwrap()
    let old = activation(initial.ticket, control)
    control.instance_generation = 3
    require(complete_tutor_step(library, control, old).is_error(), "same ID and revision, new mount")
    let waiting = tutor_prompt(library).unwrap()
    require(waiting.phase == "waiting" and waiting.completed == 0, "remount withdraws binding")
    let second = present_tutor_step(library, waiting.ticket, control).unwrap()
    control.instance_generation = 4
    require(present_tutor_step(library, second.ticket, control).is_error(), "refresh after remount")
    let current = present_tutor_step(library, tutor_prompt(library).unwrap().ticket, control).unwrap()
    require(complete_tutor_step(library, control, old).is_error(), "old mount after new presentation")
    let result = complete_tutor_step(library, control, activation(current.ticket, control)).unwrap()
    require(result.completed == 1, "initial revision zero accepted only on current mount")
end fn

fn replacement()
    let library = seal(book()).library
    let request = request_tutor(library, current_user(), "book", 4).unwrap()
    let control = target()
    let shown = present_tutor_step(library, request.ticket, control).unwrap()
    let old = activation(shown.ticket, control)
    control.instance_id = "panel-4"
    require(present_tutor_step(library, shown.ticket, control).is_error(), "replaced control")
    let next = present_tutor_step(library, tutor_prompt(library).unwrap().ticket, control).unwrap()
    require(complete_tutor_step(library, control, old).is_error(), "replacement replay")
    control.revision = 9
    require(complete_tutor_step(library, control, activation(next.ticket, control)).is_error(), "changed revision")
    let latest = present_tutor_step(library, tutor_prompt(library).unwrap().ticket, control).unwrap()
    let pending = activation(latest.ticket, control)
    require(cancel_tutor(library, latest.ticket, current_user()).unwrap().phase == "cancelled", "cancel shown")
    require(complete_tutor_step(library, control, pending).is_error(), "cancelled activation")
    let repeat = request_tutor(library, current_user(), "book", 4).unwrap()
    let another = present_tutor_step(library, repeat.ticket, control).unwrap()
    require(complete_tutor_step(library, control, pending).is_error(), "same edition, different request")
    require(tutor_prompt(library).unwrap().ticket.sequence == another.ticket.sequence, "fresh prompt retained")
    require(retire_tutor_library(library) and not retire_tutor_library(library), "one retirement")
    require(tutor_catalog(library).len() == 0 and tutor_prompt(library).is_error(), "revoked")
    let other = seal_tutor_library(session("ada", "login-1", 8), ["book.open", "book.save"], [book()]).library
    let queued = request_tutor(other, session("ada", "login-1", 8), "book", 4).unwrap()
    let rebound = present_tutor_step(other, queued.ticket, target()).unwrap()
    require(rebound.ticket.sequence == old.ticket.sequence, "same sequence on distinct generations")
    require(complete_tutor_step(other, target(), old).is_error(), "no cross-generation replay")
    require(retire_tutor_library(other), "retire live guide")
    require(complete_tutor_step(other, target(), activation(rebound.ticket, target())).is_error(), "retired activation")
    let exhausted = seal(book()).library
    exhausted.sequence = 9223372036854775807
    require(request_tutor(exhausted, current_user(), "book", 4).is_error() and exhausted.phase == "retired", "no ticket wrap")
end fn

fn main() -> i64
    refused_catalogs()
    detached_and_ordered()
    let mut i: i64 = 1
    while i <= 8
        reject_control(i)
        reject_event(i)
        i = i + 1
    end while
    remount()
    replacement()
    println("Tutor checked guide order, current controls, person, cancellation and replay")
    return 0
end fn
