# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.wiring
import nil.std.core
import nil.std.io
import anomalous.admission
import anomalous.desk
import anomalous.warrant
import anomalous.wiring

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn endpoint(source: text, atom: text, revision: i64) -> live_port
    let who = admission_subject {
        principal_id: "writer", session_id: "login-1", actor: actor_person,
        context_id: "notes", instance_id: atom, target_id: atom + "-card",
        target_generation: revision
    }
    return live_port { subject: who, generation: atom + "-generation", declaration: source }
end fn

fn shape(atom: text) -> desk_shape
    return desk_shape {
        card_id: atom + "-card", atom_id: atom, module_id: "example.studio." + atom,
        package_id: "example.studio", title: atom, state: "ready", selected: false, staged: false
    }
end fn

fn resolve(source: text) -> live_wire
    let tab = desk_tab { id: "notes", title: "Notes", package_id: "example.studio",
        application: "Studio", view_id: "edit", action_id: "", action_title: "", personal: false }
    let strip = add_desk(empty_strip(), tab).unwrap()
    let output = shape_port { atom_id: "editor", port_id: "draft", direction: "out", content_type: "text/plain" }
    let input = shape_port { atom_id: "preview", port_id: "content", direction: "in", content_type: "text/plain" }
    let edge = desk_wire { source_atom: "editor", source_port: "draft",
        target_atom: "preview", target_port: "content", connected: true }
    let desk = inspect_desk(strip, 7, 2, [shape("editor"), shape("preview")], [output, input], [edge]).unwrap()
    return live_wire { producer: endpoint(source, "editor", 1), consumer: endpoint(source, "preview", 2), desk: desk }
end fn

fn policy() -> bond_rule
    let producer = port_rule { package_id: "example.studio", package_version: "1.0.0",
        module_id: "example.studio.editor", port_id: "draft", capabilities: [] }
    let consumer = port_rule { package_id: "example.studio", package_version: "1.0.0",
        module_id: "example.studio.preview", port_id: "content", capabilities: [] }
    return bond_rule { producer: producer, consumer: consumer, content_type: "text/plain",
        label: "personal", purpose: "preview", consequence: consequence_outward }
end fn

fn connect(live: live_wire, rule: bond_rule, expires: i64, attended: bool) -> bond_result
    let producer = start_admission_session(live.producer.subject, live.producer.generation, "audit-output")
    let consumer = start_admission_session(live.consumer.subject, live.consumer.generation, "audit-input")
    return open_bond(producer, consumer, rule, live, 10, expires, attended)
end fn

fn draft(content: text) -> wire_value
    return wire_value { content_type: "text/plain", content: content, permille: 0 }
end fn

fn denied(decision: wire_decision)
    require(not is_allowed(decision.verdict) and decision.verdict.because != "", "expected reasoned refusal")
end fn

fn withheld(delivery: wire_delivery)
    denied(delivery.decision)
    require(delivery.origin_atom == "" and delivery.origin_port == "" and delivery.label == "",
        "denial disclosed provenance")
    require(delivery.value.content_type == "" and delivery.value.content == "" and delivery.value.permille == 0,
        "denial disclosed value")
end fn

fn closed(bond: wire_bond, live: live_wire)
    require(not bond.active and not bond.full and bond.content == "" and bond.permille == 0, "retained state")
    denied(emit_value(bond, live, draft("retry"), 14, true))
    withheld(use_value(bond, live, "preview", 14, true))
    require(not revoke_bond(bond), "closed twice")
end fn

fn rejected(result: bond_result, live: live_wire)
    denied(result.decision)
    closed(result.bond, live)
end fn

fn check_authority(source: text)
    let live = resolve(source)
    rejected(connect(live, policy(), 10, true), live)
    rejected(connect(live, policy(), 20, false), live)
    let mut rule = policy()
    rule.producer.capabilities = ["draft.clear"]
    let unapproved = connect(live, rule, 20, true)
    rejected(unapproved, live)
    require(unapproved.decision.link == link_expose, "missing exposure check")
    rule = policy()
    rule.label = ""
    rejected(connect(live, rule, 20, true), live)
    rule = policy()
    rule.purpose = " "
    rejected(connect(live, rule, 20, true), live)
    rule = policy()
    rule.consumer.package_version = "2.0.0"
    rejected(connect(live, rule, 20, true), live)
    rule = policy()
    rule.producer.port_id = "content"
    rejected(connect(live, rule, 20, true), live)
    rule = policy()
    rule.content_type = "image/png"
    rejected(connect(live, rule, 20, true), live)
    rule = policy()
    rule.consequence = 999
    rejected(connect(live, rule, 20, true), live)
    let agent = resolve(source)
    agent.producer.subject.actor = actor_agent
    agent.consumer.subject.actor = actor_agent
    let watched = connect(agent, policy(), 20, true)
    rejected(watched, live)
    require(watched.decision.link == link_act, "only a person may connect")
    let mixed = resolve(source)
    mixed.consumer.subject.principal_id = "another"
    rejected(connect(mixed, policy(), 20, true), live)
    let reused = resolve(source)
    reused.consumer.generation = reused.producer.generation
    rejected(connect(reused, policy(), 20, true), live)
    let pending = resolve(source)
    let edge = pending.desk.wires[0]
    edge.connected = false
    rejected(connect(pending, policy(), 20, true), live)
end fn

fn check_delivery(source: text)
    let live = resolve(source)
    let rule = policy()
    let opened = connect(live, rule, 20, true)
    require(is_allowed(opened.decision.verdict), "Studio connection")
    let bond = opened.bond
    let alias = bond
    rule.label = "changed"
    rule.purpose = "publish"
    rule.consequence = consequence_preference
    let request = draft("first")
    let unattended = emit_value(alias, live, request, 10, false)
    denied(unattended)
    require(unattended.link == link_act, "missing send attendance check")
    let mut wrong = draft("mixed")
    wrong.permille = 1
    denied(emit_value(bond, live, wrong, 10, true))
    wrong = draft("binary")
    wrong.content_type = "image/png"
    denied(emit_value(bond, live, wrong, 10, true))
    let mut limit = "x"
    while limit.len() < 65536
        limit = limit + limit
    end while
    denied(emit_value(bond, live, draft(limit + "x"), 10, true))
    withheld(use_value(alias, live, "preview", 10, true))
    require(is_allowed(emit_value(bond, live, request, 11, true).verdict), "send draft")
    request.content = "edited after send"
    let full = emit_value(alias, live, draft("overwrite"), 11, true)
    denied(full)
    require(full.link == link_emit, "missing output check")
    let wrong_use = use_value(bond, live, "publish", 12, true)
    withheld(wrong_use)
    require(wrong_use.decision.link == link_use, "missing purpose check")
    let absent = use_value(alias, live, "preview", 12, false)
    withheld(absent)
    require(absent.decision.link == link_act, "missing receive attendance check")
    let received = use_value(alias, live, "preview", 13, true)
    require(is_allowed(received.decision.verdict) and received.value.content == "first"
        and received.value.content_type == "text/plain" and received.value.permille == 0, "wrong draft")
    require(received.origin_atom == "editor" and received.origin_port == "draft"
        and received.label == "personal", "lost origin or classification")
    withheld(use_value(bond, live, "preview", 13, true))
    require(is_allowed(emit_value(bond, live, draft(limit), 14, true).verdict), "maximum text")
    require(revoke_bond(alias), "revoke live wire")
    closed(bond, live)

    # Reversible use and outward emission have separate attendance checks.
    let local = policy()
    local.consequence = consequence_arrangement
    let fresh = connect(live, local, 20, true).bond
    require(is_allowed(emit_value(fresh, live, draft("local"), 11, true).verdict), "new bond")
    require(is_allowed(use_value(fresh, live, "preview", 11, false).decision.verdict), "reversible use")
    require(revoke_admission_session(fresh.consumer), "withdraw receiver")
    denied(emit_value(fresh, live, draft("stale"), 12, true))
    closed(fresh, live)
end fn

fn check_retirement(source: text)
    for change in ["desk", "page", "links", "tab", "edge", "duplicate", "card", "module", "type",
                   "producer", "consumer", "declaration", "edition", "session", "caller", "expiry", "rollback"]
        let live = resolve(source)
        let bond = connect(live, policy(), 20, true).bond
        require(is_allowed(emit_value(bond, live, draft("private"), 12, true).verdict), "prepare " + change)
        let mut tick: i64 = 13
        if change == "desk" then live.desk.generation = 2
        else if change == "page" then live.desk.revision = 8
        else if change == "links" then live.desk.link_revision = 3
        else if change == "tab" then live.desk.tab.id = "other"
        else if change == "edge" then
            let edge = live.desk.wires[0]
            edge.connected = false
        else if change == "duplicate" then live.desk.wires.push(live.desk.wires[0])
        else if change == "card" then
            let row = live.desk.shapes[1]
            row.card_id = "replacement"
        else if change == "module" then
            let shape_row = live.desk.shapes[0]
            shape_row.module_id = "example.studio.other"
        else if change == "type" then
            let port = live.desk.ports[1]
            port.content_type = "text/html"
        else if change == "edition" then live.producer.declaration = source + "\n"
        else if change == "producer" then live.producer.generation = "next-output"
        else if change == "consumer" then live.consumer.generation = "next-input"
        else if change == "declaration" then live.consumer.declaration = source + "\n"
        else if change == "session" then require(revoke_admission_session(bond.producer), "revoke parent")
        else if change == "caller" then live.consumer.subject.session_id = "new-login"
        else if change == "expiry" then tick = 20
        else if change == "rollback" then tick = 11
        end if
        withheld(use_value(bond, live, "preview", tick, true))
        require(not bond.active, "failed to retire " + change)
        closed(bond, resolve(source))
    end for
end fn

fn main() -> i32
    let source = read_text("code/examples/studio.nildata").unwrap()
    check_authority(source)
    check_delivery(source)
    check_retirement(source)
    println("Hosted wire checks passed")
    return 0
end fn
