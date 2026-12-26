# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.monitor_wire

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.admission
import anomalous.application
import anomalous.desk
import anomalous.warrant
import anomalous.wiring

const usage: text = "application/vnd.anomalous.usage-permille.v1"
const purpose: text = "rolling peak and mean"

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

# The host supplies the rule after the person chooses Monitor access and
# connects one output. Neither declaration is a source of authority.
fn policy(module_id: text, granted: array<text>) -> bond_rule
    let output = port_rule { package_id: "org.anomalous.monitor", package_version: "1.0.0",
        module_id: module_id, port_id: "usage", capabilities: granted }
    let input = port_rule { package_id: "org.anomalous.signal", package_version: "1.0.0",
        module_id: "org.anomalous.signal.peak", port_id: "usage", capabilities: [] }
    return bond_rule { producer: output, consumer: input, content_type: usage,
        label: "system.metrics.read", purpose: purpose, consequence: consequence_execute }
end fn

fn card(suffix: text, package_id: text, module_id: text, title: text, state: text) -> desk_shape
    return desk_shape { card_id: "card-" + suffix, atom_id: "atom-" + suffix,
        package_id: package_id, module_id: module_id, title: title,
        state: state, selected: title == "Peak", staged: false }
end fn

fn port(atom: text, direction: text) -> shape_port
    return shape_port { atom_id: atom, port_id: "usage", direction: direction, content_type: usage }
end fn

# Simulate the host's three-card Wiring desk. Only the CPU output is
# selected. Restoring those endpoint IDs leaves the link inactive.
fn snapshot(connected: bool) -> desk_snapshot
    let tab = desk_tab { id: "workbench-3", title: "System usage", package_id: "org.anomalous.signal",
        application: "Signal", view_id: "personal-3", action_id: "reactor", action_title: "+ Atom", personal: true }
    let strip = desk_strip { tabs: [tab], active: tab.id, generation: 3 }
    let state = if connected then "waiting" else "locked" end if
    let receiver = if connected then "waiting" else "saved" end if
    let cpu = card("0", "org.anomalous.monitor", "org.anomalous.monitor.cpu", "CPU", state)
    let memory = card("2", "org.anomalous.monitor", "org.anomalous.monitor.memory", "Memory", state)
    let peak = card("4", "org.anomalous.signal", "org.anomalous.signal.peak", "Peak", receiver)
    let ports = [port(cpu.atom_id, "out"), port(memory.atom_id, "out"), port(peak.atom_id, "in")]
    let link = desk_wire { source_atom: cpu.atom_id, source_port: "usage",
        target_atom: peak.atom_id, target_port: "usage", connected: connected }
    let revision: i64 = if connected then 1 else 0 end if
    return inspect_desk(strip, 6, revision, [cpu, memory, peak], ports, [link]).unwrap()
end fn

fn endpoint(desk: desk_snapshot, atom: text, generation: text, source: text) -> live_port
    let row = inspect_shape(desk, atom).unwrap()
    let who = admission_subject { principal_id: "operator", session_id: "login-1", actor: actor_person,
        context_id: desk.tab.id, instance_id: row.atom_id, target_id: row.card_id, target_generation: 1 }
    return live_port { subject: who, generation: generation, declaration: source }
end fn

fn sample(amount: i64) -> wire_value
    return wire_value { content_type: usage, content: "", permille: amount }
end fn

# The two Lambda v1 declarations use unescaped ASCII. Keep the same bound
# and reject embedded control bytes before passing text to the parser.
fn declaration(path: text) -> text
    let bytes = read_regular_bytes(path, 8192).unwrap()
    let mut source = ""
    for octet in bytes
        let n = octet as i64
        require((n == 9 or n == 10 or n == 13 or n >= 32) and n <= 126 and n != 92, "declaration encoding")
        source = source + from_byte(n)
    end for
    return source
end fn

fn main() -> i32
    if arg_count() != 2 then return 2 end if
    let monitor = declaration(arg(0))
    let signal = declaration(arg(1))
    let desk = snapshot(true)
    let cpu = endpoint(desk, "atom-0", "cpu-generation", monitor)
    let memory = endpoint(desk, "atom-2", "memory-generation", monitor)
    let peak = endpoint(desk, "atom-4", "peak-generation", signal)
    # Lambda registers both outputs and requires a connection-only Peak.
    let source = open_application(monitor).unwrap()
    let target = open_application(signal).unwrap()
    let input = "org.anomalous.signal.peak"
    let plan = plan_module(target, input, desk.tab.id, peak.subject.instance_id).unwrap()
    require(plan.needs_port and plan.requires.len() == 0, "Peak must read through a port")
    for module_id in ["org.anomalous.monitor.cpu", "org.anomalous.monitor.memory"]
        require(compatible_ports(source, module_id, "usage", target, input, "usage"), "incompatible usage port")
    end for
    let producer = start_admission_session(cpu.subject, cpu.generation, "audit-1")
    let other = start_admission_session(memory.subject, memory.generation, "audit-2")
    let consumer = start_admission_session(peak.subject, peak.generation, "audit-3")
    let rule = policy("org.anomalous.monitor.cpu", ["system.metrics.read"])
    let live = live_wire { producer: cpu, consumer: peak, desk: desk }
    let saved = live_wire { producer: cpu, consumer: peak, desk: snapshot(false) }
    let wrong = live_wire { producer: memory, consumer: peak, desk: desk }
    let missing = policy("org.anomalous.monitor.cpu", [])
    let alternate = policy("org.anomalous.monitor.memory", ["system.metrics.read"])
    let refusal = open_bond(producer, consumer, missing, live, 10, 20, true).decision
    require(not refusal.verdict.allowed and refusal.link == link_expose, "missing metrics grant")
    require(not open_bond(producer, consumer, rule, saved, 10, 20, true).decision.verdict.allowed, "inactive link")
    require(not open_bond(other, consumer, alternate, wrong, 10, 20, true).decision.verdict.allowed, "wrong output")

    let opened = open_bond(producer, consumer, rule, live, 10, 20, true)
    require(opened.decision.verdict.allowed, opened.decision.verdict.because)
    let bond = opened.bond
    let mixed = sample(0)
    mixed.content = "extra"
    require(not emit_value(bond, live, mixed, 11, true).verdict.allowed, "mixed payload")
    require(not emit_value(bond, live, sample(-1), 11, true).verdict.allowed, "negative sample")
    require(not emit_value(bond, live, sample(1001), 11, true).verdict.allowed, "unbounded sample")
    require(emit_value(bond, live, sample(624), 12, true).verdict.allowed, "CPU publication")
    let unattended = use_value(bond, live, purpose, 13, false)
    require(not unattended.decision.verdict.allowed and unattended.decision.link == link_act, "unattended use")
    let reading = use_value(bond, live, purpose, 13, true)
    require(reading.decision.verdict.allowed and reading.value.permille == 624 and
            reading.value.content_type == usage and reading.label == "system.metrics.read" and
            reading.origin_atom == "atom-0" and reading.origin_port == "usage", "Peak delivery")
    require(not use_value(bond, live, purpose, 14, true).decision.verdict.allowed, "replay")
    require(emit_value(bond, live, sample(311), 15, true).verdict.allowed, "next publication")
    require(revoke_admission_session(producer), "revoke Monitor")
    let refused = use_value(bond, live, purpose, 16, true)
    require(not refused.decision.verdict.allowed and refused.value.permille == 0 and
            refused.origin_atom == "" and refused.label == "", "revoked value disclosed")
    println("Monitor and Signal wire checks passed")
    return 0
end fn
