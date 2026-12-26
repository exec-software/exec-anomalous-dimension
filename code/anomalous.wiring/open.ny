# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.wiring

import nil.std.core
import nil.std.text
import anomalous.admission
import anomalous.application
import anomalous.desk
import anomalous.warrant

# Supplied by host policy, separately from either package.
pub struct port_rule
    package_id: text
    package_version: text
    module_id: text
    port_id: text
    capabilities: array<text>
end struct

pub struct bond_rule
    producer: port_rule
    consumer: port_rule
    content_type: text
    label: text
    purpose: text
    consequence: i64
end struct

# Resolve these again for each operation. A subject's context, instance and
# target name the active desk, atom and containing card respectively.
pub struct live_port
    subject: admission_subject
    generation: text
    declaration: text
end struct

pub struct live_wire
    producer: live_port
    consumer: live_port
    desk: desk_snapshot
end struct

pub struct wire_value
    content_type: text
    content: text
    permille: i64
end struct

pub struct wire_decision
    link: i64
    verdict: Verdict
end struct

pub struct wire_delivery
    decision: wire_decision
    origin_atom: text
    origin_port: text
    label: text
    value: wire_value
end struct

# Private to the serialized host. Retain scalar snapshots, never a policy,
# client value, desk array or live lookup record supplied by reference.
pub class wire_bond
    producer: admission_session
    consumer: admission_session
    from_source: text
    to_source: text
    from_package: text
    from_module: text
    from_port: text
    to_package: text
    to_module: text
    to_port: text
    content_type: text
    label: text
    purpose: text
    consequence: i64
    desk_generation: i64
    revision: i64
    link_revision: i64
    last_tick: i64
    expires: i64
    active: bool
    full: bool
    content: text
    permille: i64
end class

pub struct bond_result
    decision: wire_decision
    bond: wire_bond
end struct

const usage_type: text = "application/vnd.anomalous.usage-permille.v1"

fn answer(link: i64, allowed: bool, reason: text) -> wire_decision
    let verdict = Verdict { allowed: allowed, because: reason, grantable: false, remedy: "" }
    return wire_decision { link: link, verdict: verdict }
end fn

fn declared(port: live_port, rule: port_rule, direction: text, content_type: text) -> bool
    let app = open_application(port.declaration)
    if app.is_error() then return false end if
    let plan = plan_port(app.unwrap(), rule.module_id, rule.port_id,
                         port.subject.context_id, port.subject.instance_id)
    if plan.is_error() then return false end if
    let endpoint = plan.unwrap()
    let owner = endpoint.owner
    if endpoint.direction != direction or endpoint.content_type != content_type or
       owner.package_id != rule.package_id or owner.package_version != rule.package_version or
       owner.surface != "card" or owner.requires.len() != rule.capabilities.len() then return false end if
    # An output that needs another live input would require tracking an
    # upstream label and its withdrawals. This host admits direct sources.
    if direction == "out" and owner.needs_port then return false end if
    for claim in owner.requires
        let mut matches: i64 = 0
        for approved in rule.capabilities
            if approved == claim then matches = matches + 1 end if
        end for
        if matches != 1 then return false end if
    end for
    return true
end fn

# Check the actual endpoints, even when revision counters match. The desk
# record is detached and mutable. Only the host can supply the current one.
fn placed(desk: desk_snapshot, who: admission_subject, package_id: text, module_id: text,
          port_id: text, direction: text, content_type: text) -> bool
    let mut found = false
    for shape in desk.shapes
        if shape.atom_id == who.instance_id then
            if found or shape.card_id != who.target_id or shape.package_id != package_id or
               shape.module_id != module_id then return false end if
            found = true
        end if
    end for
    if not found then return false end if
    let mut present = false
    for port in desk.ports
        if port.atom_id == who.instance_id and port.port_id == port_id then
            if present or port.direction != direction or port.content_type != content_type then return false end if
            present = true
        end if
    end for
    return present
end fn

fn connected(bond: wire_bond, desk: desk_snapshot) -> bool
    let source = bond.producer.subject
    let target = bond.consumer.subject
    if desk.tab.id != source.context_id or desk.generation != bond.desk_generation or
       desk.revision != bond.revision or desk.link_revision != bond.link_revision then return false end if
    if not placed(desk, source, bond.from_package, bond.from_module, bond.from_port, "out", bond.content_type) or
       not placed(desk, target, bond.to_package, bond.to_module, bond.to_port, "in", bond.content_type) then
        return false
    end if
    let mut found = false
    for wire in desk.wires
        if wire.target_atom == target.instance_id and wire.target_port == bond.to_port then
            if found or not wire.connected or wire.source_atom != source.instance_id or
               wire.source_port != bond.from_port then return false end if
            found = true
        end if
    end for
    return found
end fn

fn current_sessions(bond: wire_bond, live: live_wire) -> bool
    let source = admission_session_current(bond.producer, live.producer.generation, live.producer.subject)
    let target = admission_session_current(bond.consumer, live.consumer.generation, live.consumer.subject)
    return source and target
end fn

fn approve(bond: wire_bond, rule: bond_rule, live: live_wire, attended: bool) -> wire_decision
    let source = bond.producer.subject
    let target = bond.consumer.subject
    if not current_sessions(bond, live) or source.principal_id != target.principal_id or
       source.session_id != target.session_id or source.actor != target.actor or
       source.context_id != target.context_id or source.instance_id == target.instance_id or
       bond.producer.generation == bond.consumer.generation or bond.producer.tag == bond.consumer.tag then
        return answer(link_connect, false, "The endpoints need distinct live bindings on the same desk and session.")
    end if
    if bond.last_tick < 0 or bond.expires <= bond.last_tick or bond.desk_generation < 0 or
       bond.revision < 0 or bond.link_revision < 0 or not connected(bond, live.desk) then
        return answer(link_connect, false, "The selected connection or its lifetime is invalid.")
    end if
    if bond.content_type != "text/plain" and bond.content_type != usage_type then
        return answer(link_connect, false, "No value codec is available for this connection.")
    end if
    if is_blank(rule.label) or rule.label.len() > 128 or
       not declared(live.producer, rule.producer, "out", rule.content_type) then
        return answer(link_expose, false, "The output, classification or approved capabilities do not match.")
    end if
    if not declared(live.consumer, rule.consumer, "in", rule.content_type) then
        return answer(link_connect, false, "The destination does not match the approved input.")
    end if
    if is_blank(rule.purpose) or rule.purpose.len() > 128 then
        return answer(link_use, false, "The host must approve a specific purpose.")
    end if
    if consequence_name(rule.consequence) == "unknown" then
        return answer(link_act, false, "The host must classify the effect of using this value.")
    end if
    if not attended or source.actor != actor_person then
        return answer(link_act, false, "A person must be present to create this connection.")
    end if
    return answer(link_connect, true, "The host approved this connection for one purpose.")
end fn

# Called only after the host has authorized the two endpoints and the flow.
# An active desk edge alone cannot create a bond. No verb is authorized here.
pub fn open_bond(producer: admission_session, consumer: admission_session, rule: bond_rule,
                 live: live_wire, now: i64, expires: i64, attended: bool) -> bond_result
    let mut bond = wire_bond {
        producer: producer, consumer: consumer, from_source: "", to_source: "",
        from_package: rule.producer.package_id, from_module: rule.producer.module_id,
        from_port: rule.producer.port_id, to_package: rule.consumer.package_id,
        to_module: rule.consumer.module_id, to_port: rule.consumer.port_id,
        content_type: rule.content_type, label: rule.label, purpose: rule.purpose,
        consequence: rule.consequence, desk_generation: live.desk.generation,
        revision: live.desk.revision, link_revision: live.desk.link_revision,
        last_tick: now, expires: expires, active: false, full: false, content: "", permille: 0
    }
    let decision = approve(bond, rule, live, attended)
    if decision.verdict.allowed then
        bond.from_source = live.producer.declaration
        bond.to_source = live.consumer.declaration
        bond.active = true
    end if
    return bond_result { decision: decision, bond: bond }
end fn

fn discard(bond: wire_bond)
    let mut held = bond
    held.full = false
    held.content = ""
    held.permille = 0
end fn

pub fn revoke_bond(bond: wire_bond) -> bool
    let mut held = bond
    let active = held.active
    held.active = false
    discard(held)
    held.from_source = ""
    held.to_source = ""
    return active
end fn

fn current(bond: wire_bond, live: live_wire, now: i64) -> bool
    if not bond.active then return false end if
    if not current_sessions(bond, live) or now < bond.last_tick or now >= bond.expires or
       live.producer.declaration != bond.from_source or live.consumer.declaration != bond.to_source or
       not connected(bond, live.desk) then
        revoke_bond(bond)
        return false
    end if
    let mut held = bond
    held.last_tick = now
    return true
end fn

fn valid_value(value: wire_value) -> bool
    if value.content_type == "text/plain" then
        return value.content.len() <= 65536 and value.permille == 0
    end if
    return value.content_type == usage_type and value.content == "" and
           value.permille >= 0 and value.permille <= 1000
end fn

pub fn emit_value(bond: wire_bond, live: live_wire, value: wire_value,
                  now: i64, attended: bool) -> wire_decision
    if not current(bond, live, now) then return answer(link_connect, false, "The bond is closed.") end if
    if bond.full then return answer(link_emit, false, "A value is already waiting.") end if
    if value.content_type != bond.content_type or not valid_value(value) then
        return answer(link_emit, false, "The value does not fit this output.")
    end if
    if not attended then return answer(link_act, false, "Sending requires a person present.") end if
    let mut held = bond
    held.content = value.content
    held.permille = value.permille
    held.full = true
    return answer(link_emit, true, "One classified value is waiting for its approved use.")
end fn

fn withheld(link: i64, reason: text) -> wire_delivery
    let empty = wire_value { content_type: "", content: "", permille: 0 }
    return wire_delivery { decision: answer(link, false, reason), origin_atom: "", origin_port: "",
                           label: "", value: empty }
end fn

pub fn use_value(bond: wire_bond, live: live_wire, purpose: text,
                 now: i64, attended: bool) -> wire_delivery
    if not current(bond, live, now) then return withheld(link_connect, "The bond is closed.") end if
    if not bond.full then return withheld(link_use, "No value is waiting.") end if
    if purpose != bond.purpose then return withheld(link_use, "The requested purpose is not approved.") end if
    if not attended and not unattended_may(bond.consequence) then
        return withheld(link_act, "This use requires a person present.")
    end if
    let value = wire_value { content_type: bond.content_type, content: bond.content, permille: bond.permille }
    discard(bond)
    return wire_delivery { decision: answer(link_use, true, "Delivered for the approved purpose."),
                           origin_atom: bond.producer.subject.instance_id, origin_port: bond.from_port,
                           label: bond.label, value: value }
end fn
