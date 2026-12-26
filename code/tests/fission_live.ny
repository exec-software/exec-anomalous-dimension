# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.fission_live
import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import nil.std.nildata
import anomalous.admission
import anomalous.warrant

# Trusted test controller. The fixture simulates the two authenticated
# principals, approval events, attendance and time. Its private pipe connects
# to exactly one test driver. The driver owns and observes the QEMU children.
fn caller(agent: bool, generation: i64) -> admission_subject
    if agent then
        return admission_subject {
            principal_id: "assistant", session_id: "agent-1", actor: actor_agent,
            context_id: "lab", instance_id: "console-1", target_id: "slot-1",
            target_generation: generation
        }
    end if
    return admission_subject {
        principal_id: "operator", session_id: "person-1", actor: actor_person,
        context_id: "lab", instance_id: "console-1", target_id: "slot-1",
        target_generation: generation
    }
end fn

fn action(verb: text, capability: text, cost: i64) -> admission_rule
    let mut owner = "org.anomalous.fission.lifecycle"
    let mut result = ""
    if verb == "status" then
        owner = "org.anomalous.fission.status"
        result = "string"
    end if
    return admission_rule {
        package_id: "org.anomalous.fission", package_version: "v1-rc.1",
        module_id: owner, verb_id: verb, capabilities: [capability], gives: result,
        consequence: cost
    }
end fn

fn approve(host: admission_session, source: text, rule: admission_rule) -> admission_request
    let request = issue_session_admission(host, source, rule, new_object().unwrap(), 10, 20)
    if not is_allowed(request.verdict) then panic(request.verdict.because) end if
    return request
end fn

# Only the fresh result of this call can cause a write. The receipt records
# the decision, never the response subsequently read from the provider.
fn dispatch(host: admission_session, request: admission_request, generation: text,
            source: text, subject: admission_subject, rule: admission_rule, attended: bool) -> text
    let receipt = consume_session_admission(host, request, generation, source, subject,
                        rule.module_id, rule.verb_id, new_object().unwrap(), 10, attended)
    if receipt.sequence != 0 and not check_admission_receipt(host, receipt) then
        panic("Missing dispatch receipt")
    end if
    if not receipt.allowed then return "denied" end if
    writeln(rule.verb_id)
    flush()
    return read_line()
end fn

fn expect(actual: text, wanted: text)
    if actual != wanted then panic("Expected " + wanted + ", got " + actual) end if
end fn

fn run(host: admission_session, generation: text, source: text, subject: admission_subject,
       rule: admission_rule, wanted: text)
    let request = approve(host, source, rule)
    expect(dispatch(host, request, generation, source, subject, rule, true), wanted)
end fn

fn main() -> i32
    if arg_count() != 1 then return 2 end if
    let bytes = read_regular_bytes(arg(0), 65536)
    if bytes.is_error() then return 2 end if
    let source = from_bytes(bytes.unwrap())
    let start = action("start", "fission.vm.start", consequence_execute)
    let read = action("status", "fission.vm.status.read", consequence_outward)
    let pause = action("pause", "fission.vm.pause", consequence_interrupt)
    let resume = action("resume", "fission.vm.resume", consequence_execute)
    let stop = action("shutdown", "fission.vm.shutdown", consequence_destructive)
    let human = caller(false, 1)
    let assistant = caller(true, 1)
    let first = read_line()
    let operator = start_admission_session(human, first, "receipt-1")
    let revoked = start_admission_session(assistant, first, "receipt-2")
    run(operator, first, source, human, start, "running")
    let withdrawn = approve(revoked, source, pause)
    if not revoke_admission_session(revoked) then return 3 end if
    expect(dispatch(revoked, withdrawn, first, source, assistant, pause, true), "denied")

    let agent = start_admission_session(assistant, first, "receipt-3")
    expect(dispatch(agent, approve(agent, source, pause), first, source, human, pause, true), "denied")
    expect(dispatch(agent, approve(agent, source, read), first, source, assistant, pause, true), "denied")
    run(agent, first, source, assistant, read, "running")
    let one_pause = approve(agent, source, pause)
    expect(dispatch(agent, one_pause, first, source, assistant, pause, true), "paused")
    expect(dispatch(agent, one_pause, first, source, assistant, pause, true), "denied")
    expect(dispatch(agent, approve(agent, source, resume), first, source, assistant, resume, false), "denied")
    # The host clock is fixed at tick 10. This older approval expires exactly now.
    let expired = issue_session_admission(agent, source, resume, new_object().unwrap(), 9, 10)
    if not is_allowed(expired.verdict) then return 4 end if
    expect(dispatch(agent, expired, first, source, assistant, resume, true), "denied")
    run(operator, first, source, human, read, "paused")
    run(operator, first, source, human, resume, "running")
    run(agent, first, source, assistant, read, "running")
    let stale = approve(agent, source, stop)
    run(operator, first, source, human, stop, "stopped")
    if not revoke_admission_session(operator) then return 5 end if

    # Simulate delayed notification of guest replacement. Even if all
    # previous subject fields are replayed, the provider generation differs.
    let second = read_line()
    if first == second then return 6 end if
    let replacement = caller(false, 2)
    let other = caller(true, 2)
    let owner = start_admission_session(replacement, second, "receipt-4")
    let reader = start_admission_session(other, second, "receipt-5")
    run(owner, second, source, replacement, start, "running")
    expect(dispatch(agent, stale, second, source, assistant, stop, true), "denied")
    if revoke_admission_session(agent) then return 7 end if
    run(reader, second, source, other, read, "running")
    run(owner, second, source, replacement, stop, "stopped")
    if not revoke_admission_session(reader) or not revoke_admission_session(owner) then return 8 end if
    return 0
end fn
