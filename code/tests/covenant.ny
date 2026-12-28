# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.covenant

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.admission
import anomalous.covenant
import anomalous.warrant

const plan: text = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
const replacement: text = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdee"

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn refused(verdict: Verdict, reason: text)
    require(not verdict.allowed and not verdict.grantable and verdict.because != "", reason)
end fn

fn caller() -> admission_subject
    return admission_subject {
        principal_id: "operator", session_id: "login-7", actor: actor_agent,
        context_id: "packages", instance_id: "atoma", target_id: "dev.sdk", target_generation: 21
    }
end fn

fn update(source: text) -> admission
    let issued = covenant_update_issue(source, caller(), plan, true, 10, 20)
    require(issued.verdict.allowed, "issue update")
    return issued.grant
end fn

fn rollback(source: text) -> admission
    let issued = covenant_rollback_issue(source, caller(), plan, true, 10, 20)
    require(issued.verdict.allowed, "issue rollback")
    return issued.grant
end fn

fn check_read(source: text)
    let subject = caller()
    let unapproved = covenant_check_issue(source, subject, false, 10, 20)
    refused(unapproved.verdict, "unrequested check")
    refused(covenant_check_consume(unapproved.grant, source, subject, 11, true), "closed denial")
    let read = covenant_check_issue(source, subject, true, 10, 20)
    require(read.verdict.allowed, "authorize local check")
    let alias = read.grant
    require(covenant_check_consume(read.grant, source, subject, 10, false).allowed, "read without attendance")
    refused(covenant_check_consume(alias, source, subject, 12, true), "check replay")
    let pending = covenant_check_issue(source, subject, true, 10, 20)
    let mut other = caller()
    other.target_generation = 22
    refused(covenant_check_consume(pending.grant, source, other, 11, true), "stale read")
    let read_only = covenant_check_issue(source, subject, true, 10, 20)
    refused(covenant_update_consume(read_only.grant, source, subject, plan, 11, true), "check as update")
    refused(covenant_check_consume(read_only.grant, source, subject, 11, true), "failed check replay")
    refused(covenant_check_consume(rollback(source), source, subject, 11, true), "rollback as check")
end fn

fn check_change(source: text)
    let subject = caller()
    let unapproved = covenant_update_issue(source, subject, plan, false, 10, 20)
    refused(unapproved.verdict, "unapproved update")
    refused(covenant_update_consume(unapproved.grant, source, subject, plan, 11, true), "closed update")
    refused(covenant_rollback_issue(source, subject, plan, false, 10, 20).verdict, "unapproved rollback")
    refused(covenant_update_issue(source, subject, plan, true, 10, 10).verdict, "empty window")
    let grant = update(source)
    let alias = grant
    require(covenant_update_consume(grant, source, subject, plan, 19, true).allowed, "one attended update")
    refused(covenant_update_consume(alias, source, subject, plan, 19, true), "update replay")
    let prior = rollback(source)
    require(covenant_rollback_consume(prior, source, subject, plan, 10, true).allowed, "one rollback")
    refused(covenant_rollback_consume(prior, source, subject, plan, 10, true), "rollback replay")
    let crossed = update(source)
    refused(covenant_rollback_consume(crossed, source, subject, plan, 11, true), "update as rollback")
    refused(covenant_update_consume(crossed, source, subject, plan, 11, true), "crossed grant still live")
    refused(covenant_update_consume(rollback(source), source, subject, plan, 11, true), "rollback as update")
    let cancelled = rollback(source)
    require(revoke_admission(cancelled), "revoke")
    refused(covenant_rollback_consume(cancelled, source, subject, plan, 11, true), "cancelled rollback")
    refused(covenant_rollback_consume(rollback(source), source, subject, plan, 11, false), "unattended rollback")
    refused(covenant_rollback_consume(rollback(source), source, subject, replacement, 11, true), "retarget rollback")
    let mut weaker = update(source)
    weaker.consequence = consequence_arrangement
    refused(covenant_update_consume(weaker, source, subject, plan, 11, false), "weaker consequence")
end fn

fn reject_change(source: text, subject: admission_subject, digest: text, now: i64, attended: bool)
    let grant = update(source)
    refused(covenant_update_consume(grant, source, subject, digest, now, attended), "unexpected update")
    refused(covenant_update_consume(grant, source, caller(), plan, 12, true), "refusal left grant live")
end fn

fn check_binding(source: text)
    reject_change(source, caller(), replacement, 11, true)
    reject_change(source, caller(), plan, 11, false)
    reject_change(source, caller(), plan, 9, true)
    reject_change(source, caller(), plan, 20, true)
    let mut who = caller()
    who.target_id = "prod.sdk"
    reject_change(source, who, plan, 11, true)
    who = caller()
    who.target_generation = 22
    reject_change(source, who, plan, 11, true)
    who.target_generation = 0
    refused(covenant_check_issue(source, who, true, 10, 20).verdict, "unprovisioned target")
    who = caller()
    who.principal_id = "other"
    reject_change(source, who, plan, 11, true)
    who = caller()
    who.session_id = "login-8"
    reject_change(source, who, plan, 11, true)
    who = caller()
    who.actor = actor_person
    reject_change(source, who, plan, 11, true)
    let person = covenant_update_issue(source, who, plan, true, 10, 20)
    require(covenant_update_consume(person.grant, source, who, plan, 11, true).allowed, "person update")
    who.actor = actor_host
    refused(covenant_rollback_issue(source, who, plan, true, 10, 20).verdict, "host as principal")
end fn

fn check_policy(source: text)
    let subject = caller()
    for bad in ["", plan + "0", replace_first(plan, "0", ""), replace_first(plan, "a", "A"),
                replace_first(plan, "f", "g"), replace_first(plan, "9", "\n")]
        refused(covenant_update_issue(source, subject, bad, true, 10, 20).verdict, "bad update digest")
        refused(covenant_rollback_issue(source, subject, bad, true, 10, 20).verdict, "bad rollback digest")
        reject_change(source, subject, bad, 11, true)
    end for
    let changes = replace_first(source, "covenant.environment.update", "covenant.environment.check")
    refused(covenant_update_issue(changes, subject, plan, true, 10, 20).verdict, "weaker policy")
    let reads = replace_first(source, "covenant.environment.check", "covenant.environment.update")
    refused(covenant_check_issue(reads, subject, true, 10, 20).verdict, "changed check")
    let restores = replace_first(source, "covenant.environment.rollback", "covenant.environment.update")
    refused(covenant_rollback_issue(restores, subject, plan, true, 10, 20).verdict, "changed rollback")
    let edition = replace_first(source, "v1-rc.1", "v2")
    refused(covenant_update_issue(edition, subject, plan, true, 10, 20).verdict, "changed version")
    refused(covenant_update_consume(update(source), source + "\n", subject, plan, 11, true), "changed source")
end fn

fn main() -> i32
    require(arg_count() == 1, "supply a Covenant declaration")
    let bytes = read_regular_bytes(arg(0), 65536).unwrap()
    for value in bytes
        require((value as i32) != 0, "NUL in declaration")
    end for
    let source = from_bytes(bytes)
    check_read(source)
    check_change(source)
    check_binding(source)
    check_policy(source)
    println("Covenant checked read, update, rollback, plan, caller, generation, attendance and replay")
    return 0
end fn
