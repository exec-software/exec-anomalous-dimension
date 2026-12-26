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

fn approve(source: text, subject: admission_subject, rule: admission_rule) -> admission
    let issued = issue_admission(source, subject, rule, new_object().unwrap(), 10, 20)
    if not is_allowed(issued.verdict) then panic(issued.verdict.because) end if
    return issued.grant
end fn

# This is the only place that writes to the private control pipe. A denial
# emits nothing. The test driver independently checks the exact command
# sequence and requires a matching state observed through Fission.
fn dispatch(source: text, subject: admission_subject, rule: admission_rule,
            grant: admission, attended: bool) -> text
    let verdict = consume_admission(grant, source, subject, rule.module_id, rule.verb_id,
                                    new_object().unwrap(), 10, attended)
    if not is_allowed(verdict) then return "denied" end if
    writeln(rule.verb_id)
    flush()
    return read_line()
end fn

fn expect(actual: text, wanted: text)
    if actual != wanted then panic("Expected " + wanted + ", got " + actual) end if
end fn

fn run(source: text, subject: admission_subject, rule: admission_rule, wanted: text)
    expect(dispatch(source, subject, rule, approve(source, subject, rule), true), wanted)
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
    # One fixed logical instant. This older approval expires exactly now.
    let expired = issue_admission(source, assistant, resume, new_object().unwrap(), 9, 10)
    if not is_allowed(expired.verdict) then return 4 end if
    run(source, human, start, "running")
    let stale = approve(source, assistant, stop)
    let withdrawn = approve(source, assistant, pause)
    if not revoke_admission(withdrawn) then return 3 end if
    expect(dispatch(source, assistant, pause, withdrawn, true), "denied")
    expect(dispatch(source, human, pause, approve(source, assistant, pause), true), "denied")
    expect(dispatch(source, assistant, pause, approve(source, assistant, read), true), "denied")
    run(source, assistant, read, "running")

    let one_pause = approve(source, assistant, pause)
    expect(dispatch(source, assistant, pause, one_pause, true), "paused")
    expect(dispatch(source, assistant, pause, one_pause, true), "denied")
    expect(dispatch(source, assistant, resume, approve(source, assistant, resume), false), "denied")
    expect(dispatch(source, assistant, resume, expired.grant, true), "denied")
    run(source, human, read, "paused")
    run(source, human, resume, "running")
    run(source, assistant, read, "running")
    run(source, human, stop, "stopped")

    # A new child occupies the same slot. Keep an old, unused approval to
    # prove that generation matching alone prevents its use on the new child.
    let replacement = caller(false, 2)
    let other = caller(true, 2)
    run(source, replacement, start, "running")
    expect(dispatch(source, other, stop, stale, true), "denied")
    run(source, other, read, "running")
    run(source, replacement, stop, "stopped")
    return 0
end fn
