# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.oculus_wire
import nil.std.core
import nil.std.io
import anomalous.desk
import anomalous.warrant
import anomalous.admission
import anomalous.wiring
import lambda.host.wiring
import lambda.surface.monitor
import oculus.lambda.inspection
import oculus.lambda.uniscreen

fn require(ok: bool, why: text)
    if not ok then panic(why) end if
end fn

fn toggle_access(s: Uniscreen)
    screen_key(s, 112, false)
    screen_key(s, 9, false)
    screen_key(s, 13, false)
end fn

fn connected_screen() -> Uniscreen
    let s = new_screen()
    install_packages(s, true, true, true)
    add_wiring_desk(s)
    let bare = inspect_screen(s).unwrap()
    require(bare.wires.len() == 0 and bare.shapes[0].state == "locked", "initial permission")
    toggle_access(s)
    screen_key(s, 13, false)
    screen_key(s, 13, false)
    monitor_update(s.feed, 1000, 371, 826)
    sync_readings(s, 1000)
    let shot = inspect_screen(s).unwrap()
    require(shot.wires.len() == 1 and shot.wires[0].connected and
            shot.wires[0].source_atom == "atom-0" and shot.wires[0].target_atom == "atom-4" and
            shot.wires[0].source_port == "usage" and shot.wires[0].target_port == "usage" and
            shot.link_revision > bare.link_revision, "expected CPU to Peak wire")
    require(shot.shapes[0].state == "live" and shot.shapes[2].state == "live", "live placements")
    let book = current_book(s)
    let peak = wire_reading(book.wires, book.desk, 2)
    require(peak.live and peak.current == 371 and peak.count == 1, "Lambda must deliver CPU, never Memory")
    return s
end fn

fn disconnect(s: Uniscreen, revoke: bool)
    let prior = inspect_screen(s).unwrap()
    if revoke then
        toggle_access(s)
    else
        screen_key(s, 127, false)
    end if
    let after = inspect_screen(s).unwrap()
    if revoke then
        require(after.shapes[0].state == "locked" and after.shapes[2].state == "saved" and
                after.wires.len() == 1 and not after.wires[0].connected, "revocation parks wire")
    else
        require(after.wires.len() == 0 and after.shapes[2].state == "unconnected", "Delete removes wire")
    end if
    # Parking a saved wire in c0e6304 leaves the topology counter unchanged.
    # An authorization check must inspect the connected flag on the edge.
    if revoke then
        require(prior.link_revision == after.link_revision, "expected stable saved topology")
    else
        require(prior.link_revision < after.link_revision, "Delete must advance the topology")
    end if
    require(prior.wires[0].connected, "immutable connected snapshot")
    let book = current_book(s)
    require(not wire_reading(book.wires, book.desk, 2).live, "no Lambda sample after disconnection")
end fn

fn endpoint(desk: desk_snapshot, atom: text, generation: text, declaration: text) -> live_port
    let shape = inspect_shape(desk, atom).unwrap()
    let subject = admission_subject {
        principal_id: "operator", session_id: "interactive-7", actor: actor_person,
        context_id: desk.tab.id, instance_id: shape.atom_id, target_id: shape.card_id,
        target_generation: 1
    }
    return live_port { subject: subject, generation: generation, declaration: declaration }
end fn

fn current_edge(s: Uniscreen, monitor: text, signal: text) -> live_wire
    let shot = inspect_screen(s).unwrap()
    return live_wire {
        producer: endpoint(shot, "atom-0", "monitor-1", monitor),
        consumer: endpoint(shot, "atom-4", "signal-1", signal),
        desk: shot
    }
end fn

fn usage_rule() -> bond_rule
    let cpu = port_rule {
        package_id: "org.anomalous.monitor", package_version: "1.0.0",
        module_id: "org.anomalous.monitor.cpu", port_id: "usage", capabilities: ["system.metrics.read"]
    }
    let peak = port_rule {
        package_id: "org.anomalous.signal", package_version: "1.0.0",
        module_id: "org.anomalous.signal.peak", port_id: "usage", capabilities: []
    }
    return bond_rule {
        producer: cpu, consumer: peak, content_type: "application/vnd.anomalous.usage-permille.v1",
        label: "system.metrics.read", purpose: "rolling peak and mean", consequence: consequence_execute
    }
end fn

fn check_wire(monitor: text, signal: text, revoke: bool)
    let s = connected_screen()
    let edge = current_edge(s, monitor, signal)
    let rule = usage_rule()
    # Test-only host bindings. No application can supply these IDs.
    let suffix = if revoke then "alpha" else "beta" end if
    let sender = start_admission_session(edge.producer.subject, edge.producer.generation, "send-" + suffix)
    let receiver = start_admission_session(edge.consumer.subject, edge.consumer.generation, "receive-" + suffix)
    let opened = open_bond(sender, receiver, rule, edge, 1000, 3000, true)
    require(opened.decision.verdict.allowed, opened.decision.verdict.because)
    let bond = opened.bond

    require(not use_value(bond, edge, rule.purpose, 1000, true).decision.verdict.allowed,
            "opening a bond must not import the previous sample")
    # Use a fresh reading, after admission. The real Lambda host and the
    # Dimension transport must agree about the CPU value and selected port.
    monitor_update(s.feed, 1200, 614, 832)
    sync_readings(s, 1200)
    let book = current_book(s)
    let peak = wire_reading(book.wires, book.desk, 2)
    let value = wire_value {
        content_type: rule.content_type, content: "", permille: s.feed.cpu[s.feed.next - 1] as i64
    }
    let sent = emit_value(bond, current_edge(s, monitor, signal), value, 1200, true)
    require(sent.verdict.allowed, sent.verdict.because)
    let result = use_value(bond, current_edge(s, monitor, signal), rule.purpose, 1201, true)
    require(result.decision.verdict.allowed and result.origin_atom == "atom-0" and
            result.origin_port == "usage" and result.label == rule.label and
            result.value.content_type == rule.content_type and result.value.permille == 614 and
            result.value.permille == (peak.current as i64) and peak.count == 2, "CPU and Peak disagree")

    # Queue one value before the user removes access or deletes the cable.
    monitor_update(s.feed, 1400, 527, 179)
    sync_readings(s, 1400)
    let pending = wire_value {
        content_type: rule.content_type, content: "", permille: s.feed.cpu[s.feed.next - 1] as i64
    }
    require(emit_value(bond, current_edge(s, monitor, signal), pending, 1400, true).verdict.allowed,
            "second CPU sample")
    disconnect(s, revoke)
    let inactive = current_edge(s, monitor, signal)
    let blocked = use_value(bond, inactive, rule.purpose, 1401, true)
    require(not blocked.decision.verdict.allowed and blocked.decision.link == link_connect and
            blocked.value.content_type == "" and blocked.value.content == "" and
            blocked.value.permille == 0 and blocked.label == "" and blocked.origin_atom == "" and
            blocked.origin_port == "", "inactive edge disclosed a queued sample")
    require(not open_bond(sender, receiver, rule, inactive, 1402, 3000, true).decision.verdict.allowed,
            "inactive edge approved a new bond")
    require(not emit_value(bond, edge, value, 1403, true).verdict.allowed and
            not use_value(bond, edge, rule.purpose, 1404, true).decision.verdict.allowed,
            "old connected snapshot revived the revoked bond")
    if revoke then
        println("CPU to Peak delivered 614 permille. With unchanged link revision, withdrawing Monitor access withheld the pending sample.")
    else
        println("CPU to Peak delivered 614 permille. Deleting the cable withheld the pending sample.")
    end if
end fn

fn main() -> i32
    let monitor = read_text("../lambda/packages/monitor/application.nildata").unwrap()
    let signal = read_text("../lambda/packages/signal/application.nildata").unwrap()
    check_wire(monitor, signal, true)
    check_wire(monitor, signal, false)
    println("Oculus and Dimension live wire checks passed")
    return 0
end fn
