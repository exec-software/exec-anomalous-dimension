# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.network

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.admission
import anomalous.network
import anomalous.warrant

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn refused(verdict: Verdict, reason: text)
    require(not verdict.allowed and not verdict.grantable and verdict.because != "", reason)
end fn

fn caller() -> admission_subject
    return admission_subject {
        principal_id: "operator", session_id: "login-7", actor: actor_agent,
        context_id: "settings", instance_id: "atoma", target_id: "guest.a", target_generation: 21
    }
end fn

fn approved_read(source: text, reading: text) -> admission
    let issued = network_read_issue(source, caller(), reading, true, 10, 20)
    require(issued.verdict.allowed, "Expected approval for " + reading)
    return issued.grant
end fn

fn reject_attempt(source: text, who: admission_subject, reading: text, now: i64)
    let grant = approved_read(source, "device")
    refused(network_read_consume(grant, source, who, reading, now, true), "unexpected disclosure")
    refused(network_read_consume(grant, source, caller(), "device", 12, true), "denial left grant live")
end fn

fn change(line: text, before: text, after: text) -> text
    let result = replace_first(line, before, after)
    require(result != line, "test mutation missed " + before)
    return result
end fn

fn check_device(line: text, absent: text)
    let device = network_device_read(line).unwrap()
    require(device.opened and device.kept and device.receive_buffers == 4 and device.refusal == "", "device")
    let missing = network_device_read(absent).unwrap()
    require(not missing.opened and not missing.kept and missing.refusal == "absent", "absent")
    let dropped = network_device_read(change(line, "\"kept\":true", "\"kept\":false")).unwrap()
    require(dropped.opened and not dropped.kept, "dropped")
    for bad in [change(line, "\"opened\":true", "\"opened\":false"),
                change(line, "52:54", "53:54"), change(line, "52:54", "52:gg"),
                change(line, "\"buffers\":4", "\"buffers\":65536"),
                change(line, "\"kept\":true", "\"kept\":\"true\""),
                change(line, "\"schema\":1", "\"schema\":2"), change(line, "info", "warn"),
                change(line, "\"schema\":1", "\"schema\":1,\"schema\":1"),
                change(line, "\"mac\"", "\"extra\""), line + line, line + "\n", line + "\r", repeat(" ", 1025)]
        require(network_device_read(bad).is_error(), "accepted invalid device")
    end for
end fn

fn check_address(line: text)
    let lease = network_address_read(line).unwrap()
    require(lease.address.unwrap() == "10.0.2.15" and lease.lease_seconds.unwrap() == 86400, "lease")
    let zero = change(line, "86400", "0")
    let unnamed = change(zero, "\"lease_named\":true", "\"lease_named\":false")
    require(network_address_read(zero).unwrap().lease_seconds.unwrap() == 0, "zero lease")
    require(network_address_read(unnamed).unwrap().lease_seconds.is_none(), "unknown lease")
    let unheld = change(unnamed, "\"held_after\":true", "\"held_after\":false")
    let pending = change(change(unheld, "\"granted\":\"10.0.2.15\"", "\"granted\":\"0.0.0.0\""), "10.0.2.2", "0.0.0.0")
    let refused = change(pending, "\"claim_refusal\":\"\"", "\"claim_refusal\":\"nothing_acknowledged\"")
    let offer = network_address_read(refused).unwrap()
    require(offer.claimed and not offer.held_after and offer.address.is_none() and
            offer.refusal == "nothing_acknowledged", "an offer is not a grant")
    for bad in [unheld, pending, change(line, "10.0.2.15", "10.0.2.16"), change(line, "10.0.2.2", "256.0.2.2"),
                change(line, "86400", "4294967296"), change(line, "86400", "0.1"),
                change(line, "\"lease_named\":true", "\"lease_named\":false"),
                change(line, "\"claimed\":true", "\"claimed\":false")]
        require(network_address_read(bad).is_error(), "accepted invalid lease")
    end for
end fn

fn check_policy(head: text, a: text, b: text, first: text, second: text, tail: text)
    let opening = firewall_policy_read("opening", [head, a, b]).unwrap()
    require(opening.sequence.is_none() and opening.default_refuses and opening.rules.len() == 2, "boot")
    let control = opening.rules[0]
    require(control.at == 0 and control.allows and control.protocol.unwrap() == 1 and control.to_port.is_none() and
            control.source.unwrap() == "10.0.2.0" and control.source_prefix.unwrap() == 24, "first rule")
    let datagram = opening.rules[1]
    require(datagram.at == 1 and datagram.allows and datagram.protocol.unwrap() == 17 and datagram.to_port.unwrap() == 68 and
            datagram.source.is_none() and datagram.source_prefix.is_none(), "second rule")
    let asked = firewall_policy_read("asked", [first, second, tail]).unwrap()
    require(asked.moment == "asked" and asked.sequence.unwrap() == "1" and asked.default_refuses, "show")
    let zero = change(change(first, "\"protocol\":1", "\"protocol\":0"), "\"to_port\":null", "\"to_port\":0")
    let changed = change(change(zero, "true", "false"), "\"from_prefix\":24", "\"from_prefix\":0")
    let reported = firewall_policy_read("asked", [changed, second, tail]).unwrap().rules[0]
    require(not reported.allows and reported.protocol.unwrap() == 0 and reported.to_port.unwrap() == 0 and
            reported.source_prefix.unwrap() == 0, "zero selectors")
    let empty = change(change(tail, "\"rules\":2", "\"rules\":0"), "true", "false")
    let clear = firewall_policy_read("asked", [empty]).unwrap()
    require(clear.rules.len() == 0 and not clear.default_refuses, "empty report")
    let last = change(tail, "\"sequence\":1", "\"sequence\":18446744073709551615")
    require(firewall_policy_read("asked", [first, second, last]).unwrap().sequence.unwrap() == "18446744073709551615", "sequence")
    let mut full: array<text> = []
    let mut index: i64 = 0
    while index < 8
        full.push(change(first, "\"at\":0", "\"at\": " + Convert.i64_to_text(index)))
        index = index + 1
    end while
    full.push(change(tail, "\"rules\":2", "\"rules\":8"))
    require(firewall_policy_read("asked", full).unwrap().rules.len() == 8, "full report")
    full.push(tail)
    require(firewall_policy_read("asked", full).is_error(), "over capacity")
    require(firewall_policy_read("opening", [head, b, a]).is_error(), "order")
    require(firewall_policy_read("opening", [head, a, a]).is_error(), "duplicate index")
    require(firewall_policy_read("opening", [head, a]).is_error(), "missing rule")
    require(firewall_policy_read("opening", [head, first, b]).is_error(), "mixed reports")
    require(firewall_policy_read("asked", [first, second]).is_error(), "missing summary")
    require(firewall_policy_read("opening", [first, second, tail]).is_error(), "wrong framing")
    require(firewall_policy_read("current", [first, second, tail]).is_error(), "invented moment")
    for bad in [change(head, "true", "false"), change(head, "\"rules_held\":2", "\"rules_held\":1"),
                change(head, "\"rules_asked_for\":2", "\"rules_asked_for\":3")]
        require(firewall_policy_read("opening", [bad, a, b]).is_error(), "bad boot header")
    end for
    for bad in [change(first, "\"protocol\":1", "\"protocol\":256"), change(first, "null", "65536"),
                change(first, "null", "-1"), change(first, "null", "\"0\""), change(first, "null", "-0"),
                change(first, "null", "false"), change(first, "\"to_port\":null,", ""),
                change(first, "10.0.2.0", "010.0.2.0"), change(first, "10.0.2.0", "10..2.0"),
                change(first, "10.0.2.0", "10.0.2.256"), change(first, "24", "33"), change(first, "24", "null"),
                change(first, "true", "1"), change(first, "null", "null,\"to_port\":68")]
        require(firewall_policy_read("asked", [bad, second, tail]).is_error(), "bad rule: " + bad)
    end for
    for bad in [change(tail, "\"sequence\":1", "\"sequence\":0"),
                change(tail, "show", "add"), change(tail, "\"room\":8", "\"room\":9"),
                change(tail, "\"rules\":2", "\"rules\":1"), change(tail, "true", "null"),
                change(last, "18446744073709551615", "18446744073709551616")]
        require(firewall_policy_read("asked", [first, second, bad]).is_error(), "bad trailer")
    end for
end fn

fn main() -> i32
    require(arg_count() == 10, "Supply a declaration and two boot captures")
    check_device(arg(1), arg(9))
    check_address(arg(2))
    check_policy(arg(3), arg(4), arg(5), arg(6), arg(7), arg(8))
    let source = read_text(arg(0)).unwrap()
    let who = caller()
    for reading in ["device", "address", "firewall"]
        let denied = network_read_issue(source, who, reading, false, 10, 20)
        refused(denied.verdict, "missing approval")
        refused(network_read_consume(denied.grant, source, who, reading, 11, true), "closed denial")
        let grant = approved_read(source, reading)
        let alias = grant
        require(network_read_consume(grant, source, who, reading, 10, false).allowed, "local read")
        refused(network_read_consume(alias, source, who, reading, 11, true), "read replay")
        let changed = replace_first(source, "network." + reading + ".read", "network.other.read")
        refused(network_read_issue(changed, who, reading, true, 10, 20).verdict, "changed capability")
    end for
    for bad in ["", "DEVICE", "device.read", "firewall.write"]
        refused(network_read_issue(source, who, bad, true, 10, 20).verdict, "unknown reading")
        reject_attempt(source, who, bad, 11)
    end for
    reject_attempt(source, who, "address", 11)
    reject_attempt(source, who, "firewall", 11)
    reject_attempt(source, who, "device", 9)
    reject_attempt(source, who, "device", 20)
    let mut other = caller()
    other.target_generation = 22
    reject_attempt(source, other, "device", 11)
    other = caller()
    other.target_id = "guest.b"
    reject_attempt(source, other, "device", 11)
    other = caller()
    other.session_id = "login-8"
    reject_attempt(source, other, "device", 11)
    other = caller()
    other.actor = actor_person
    reject_attempt(source, other, "device", 11)
    let stale = approved_read(source, "device")
    refused(network_read_consume(stale, source + "\n", who, "device", 11, true), "changed source")
    let revoked = approved_read(source, "address")
    require(revoke_admission(revoked), "revoke")
    refused(network_read_consume(revoked, source, who, "address", 11, true), "revoked")
    println("Network checked three independent reads, caller, generation, expiry and replay")
    return 0
end fn
