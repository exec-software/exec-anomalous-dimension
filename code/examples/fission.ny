# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.fission

import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.system
import nil.std.text
import anomalous.application
import anomalous.warrant
import anomalous.admission

# This example acts as the trusted host. Its operator, guest, clock and
# approvals are fixtures. Only the package declaration is read from disk.
fn selected_guest(generation: i64) -> admission_subject
    return admission_subject {
        principal_id: "demo.assistant", session_id: "session-1", actor: actor_agent,
        context_id: "lab", instance_id: "panel-1",
        target_id: "guest-1", target_generation: generation
    }
end fn

# These are independent host decisions. Never copy rights from a package
# into a grant. The public build summary and private guest state are distinct.
fn status_rule() -> admission_rule
    return admission_rule {
        package_id: "org.anomalous.fission", package_version: "v1-rc.1",
        module_id: "org.anomalous.fission.status", verb_id: "status",
        capabilities: ["fission.vm.status.read"], gives: "string",
        consequence: consequence_outward
    }
end fn

fn lifecycle(verb: text, capability: text, effect: i64) -> admission_rule
    return admission_rule {
        package_id: "org.anomalous.fission", package_version: "v1-rc.1",
        module_id: "org.anomalous.fission.lifecycle", verb_id: verb,
        capabilities: [capability], gives: "", consequence: effect
    }
end fn

fn public_summary(app: Value, args: Value) -> bool
    let host = "org.anomalous.fission.host"
    let request = plan_invocation(app, host, "status", "lab", "panel-1")
    if request.is_error() then return false end if
    let plan = request.unwrap()
    return plan.package_id == "org.anomalous.fission" and plan.requires.len() == 0 and
           plan.gives == "string" and not plan.needs_port and matches_arguments(app, host, "status", args)
end fn

# Each successful use spends a fresh approval. This function only checks
# the verdict. It cannot load a provider, launch a VM or dispatch a verb.
fn approved_once(source: text, subject: admission_subject, rule: admission_rule, args: Value) -> bool
    let issued = issue_admission(source, subject, rule, args, 10, 20)
    if not is_allowed(issued.verdict) then return false end if
    let used = consume_admission(issued.grant, source, subject, rule.module_id, rule.verb_id, args, 11, true)
    if not is_allowed(used) then return false end if
    let replay = consume_admission(issued.grant, source, subject, rule.module_id, rule.verb_id, args, 12, true)
    if is_allowed(replay) then return false end if

    let unwatched = issue_admission(source, subject, rule, args, 10, 20)
    if not is_allowed(unwatched.verdict) then return false end if
    return not is_allowed(consume_admission(unwatched.grant, source, subject, rule.module_id, rule.verb_id, args, 11, false))
end fn

fn scope_checks(source: text, subject: admission_subject, args: Value) -> bool
    let read = status_rule()
    let controls = "org.anomalous.fission.lifecycle"
    let other = selected_guest(2)
    let extra = from_json("{\"guest\":\"guest-2\"}").unwrap()
    if is_allowed(issue_admission(source, subject, read, extra, 10, 20).verdict) then return false end if

    let limited = issue_admission(source, subject, read, args, 10, 20)
    if not is_allowed(limited.verdict) then return false end if
    if is_allowed(consume_admission(limited.grant, source, subject, controls, "pause", args, 11, true)) then return false end if
    # A failed attempt also spends the grant.
    if is_allowed(consume_admission(limited.grant, source, subject, read.module_id, "status", args, 12, true)) then return false end if

    let scoped = issue_admission(source, subject, read, args, 10, 20)
    if not is_allowed(scoped.verdict) then return false end if
    if is_allowed(consume_admission(scoped.grant, source, other, read.module_id, "status", args, 11, true)) then return false end if

    let stop = lifecycle("shutdown", "fission.vm.shutdown", consequence_destructive)
    let revoked = issue_admission(source, subject, stop, args, 10, 20)
    if not is_allowed(revoked.verdict) or not revoke_admission(revoked.grant) then return false end if
    return not is_allowed(consume_admission(revoked.grant, source, subject, controls, "shutdown", args, 11, true))
end fn

fn fail(reason: text) -> i32
    write_error("Fission check failed. " + reason + "\n")
    return 1
end fn

fn main() -> i32
    if arg_count() != 1 then return fail("Supply the Fission declaration path.") end if
    let bytes = read_regular_bytes(arg(0), 65536)
    if bytes.is_error() then return fail("Cannot read the declaration.") end if
    let source = from_bytes(bytes.unwrap())
    let opened = open_application(source)
    if opened.is_error() then return fail("Invalid application declaration.") end if
    let args = new_object().unwrap()
    let subject = selected_guest(1)
    if not public_summary(opened.unwrap(), args) then return fail("Unexpected host status contract.") end if
    if not approved_once(source, subject, status_rule(), args) then return fail("Guest status contract changed.") end if
    let actions: array<admission_rule> = [
        lifecycle("start", "fission.vm.start", consequence_execute),
        lifecycle("pause", "fission.vm.pause", consequence_interrupt),
        lifecycle("resume", "fission.vm.resume", consequence_execute),
        lifecycle("shutdown", "fission.vm.shutdown", consequence_destructive)
    ]
    for action in actions
        if not approved_once(source, subject, action, args) then return fail("Unexpected lifecycle contract for " + action.verb_id + ".") end if
    end for
    if not scope_checks(source, subject, args) then return fail("Approval scope check failed.") end if
    writeln("Fission host status is public.")
    writeln("Read-only status approved for " + subject.target_id + ". The sample snapshot shows a paused guest.")
    writeln("Checked separate approvals for start, pause, resume and shutdown.")
    writeln("No guest provider was called.")
    return 0
end fn
