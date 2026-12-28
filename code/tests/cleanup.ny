# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.cleanup

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.admission
import anomalous.cleanup
import anomalous.warrant

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn caller() -> admission_subject
    return admission_subject {
        principal_id: "user-1", session_id: "login-2", actor: actor_agent,
        context_id: "settings", instance_id: "atoma", target_id: "volume-3", target_generation: 4
    }
end fn

fn refused(verdict: Verdict, reason: text)
    require(not verdict.allowed and not verdict.grantable and verdict.because != "", reason)
end fn

fn approved_apply(source: text) -> admission
    let issued = cleanup_apply_issue(source, caller(), "plan:7", true, 10, 20)
    require(issued.verdict.allowed, "issue attended cleanup")
    return issued.grant
end fn

fn check_preview(source: text)
    let subject = caller()
    let rejected = cleanup_preview_issue(source, subject, false, false, 10, 20)
    refused(rejected.verdict, "unrequested preview")
    refused(cleanup_preview_consume(rejected.grant, source, subject, false, 11, true), "declined preview")
    let issued = cleanup_preview_issue(source, subject, false, true, 10, 20)
    require(issued.verdict.allowed, "issue preview")
    let alias = issued.grant
    require(cleanup_preview_consume(issued.grant, source, subject, false, 10, false).allowed, "local preview")
    refused(cleanup_preview_consume(alias, source, subject, false, 11, true), "preview replay")
    let scoped = cleanup_preview_issue(source, subject, false, true, 10, 20)
    refused(cleanup_preview_consume(scoped.grant, source, subject, true, 11, true), "widen trash scope")
    refused(cleanup_preview_consume(scoped.grant, source, subject, false, 12, true), "failed attempt replay")
    let opt_in = cleanup_preview_issue(source, subject, true, true, 10, 20)
    require(cleanup_preview_consume(opt_in.grant, source, subject, true, 11, true).allowed, "explicit trash")
    let read_only = cleanup_preview_issue(source, subject, true, true, 10, 20)
    refused(cleanup_apply_consume(read_only.grant, source, subject, "plan:7", 11, true), "preview as apply")
    refused(cleanup_preview_consume(approved_apply(source), source, subject, false, 11, true), "apply as preview")
end fn

fn check_denial(source: text, subject: admission_subject, ticket: text, now: i64, attended: bool)
    let approved = approved_apply(source)
    refused(cleanup_apply_consume(approved, source, subject, ticket, now, attended), "invalid apply accepted")
    refused(cleanup_apply_consume(approved, source, caller(), "plan:7", 12, true), "failed apply replay")
end fn

fn check_apply(source: text)
    let subject = caller()
    let rejected = cleanup_apply_issue(source, subject, "plan:7", false, 10, 20)
    refused(rejected.verdict, "unapproved cleanup")
    refused(cleanup_apply_consume(rejected.grant, source, subject, "plan:7", 11, true), "declined cleanup")
    let grant = approved_apply(source)
    let alias = grant
    require(cleanup_apply_consume(grant, source, subject, "plan:7", 11, true).allowed, "attended agent apply")
    refused(cleanup_apply_consume(alias, source, subject, "plan:7", 12, true), "apply replay")
    let cancelled = approved_apply(source)
    require(revoke_admission(cancelled), "cancel")
    refused(cleanup_apply_consume(cancelled, source, subject, "plan:7", 11, true), "revoked apply")
    check_denial(source, subject, "plan:7", 11, false)
    check_denial(source, subject, "plan:8", 11, true)
    check_denial(source, subject, "plan:7", 9, true)
    check_denial(source, subject, "plan:7", 20, true)
    let mut changed = caller()
    changed.target_generation = 5
    check_denial(source, changed, "plan:7", 11, true)
    changed = caller()
    changed.principal_id = "user-2"
    check_denial(source, changed, "plan:7", 11, true)
    changed = caller()
    changed.session_id = "login-3"
    check_denial(source, changed, "plan:7", 11, true)
    changed = caller()
    changed.actor = actor_person
    check_denial(source, changed, "plan:7", 11, true)
    let person = cleanup_apply_issue(source, changed, "plan:9", true, 10, 20)
    require(cleanup_apply_consume(person.grant, source, changed, "plan:9", 11, true).allowed, "person apply")
    changed.actor = actor_host
    refused(cleanup_apply_issue(source, changed, "plan:7", true, 10, 20).verdict, "host impersonation")
    let mut long_ticket = "x"
    while long_ticket.len() < 128
        long_ticket = long_ticket + long_ticket
    end while
    require(cleanup_apply_issue(source, subject, long_ticket, true, 10, 20).verdict.allowed, "128 byte ticket")
    for bad in ["", " ", "/path", "..", "plan\n7", long_ticket + "x"]
        refused(cleanup_apply_issue(source, subject, bad, true, 10, 20).verdict, "malformed ticket")
        check_denial(source, subject, bad, 11, true)
    end for
end fn

fn check_contract(source: text)
    let subject = caller()
    let wrong_read = replace_first(source, "cleanup.storage.preview", "cleanup.storage.apply")
    refused(cleanup_preview_issue(wrong_read, subject, false, true, 10, 20).verdict, "different read contract")
    let changed = replace_first(source, "cleanup.storage.apply", "cleanup.storage.preview")
    refused(cleanup_apply_issue(changed, subject, "plan:7", true, 10, 20).verdict, "weaker apply contract")
    let edition = replace_first(source, "v1-rc.1", "v2")
    refused(cleanup_apply_issue(edition, subject, "plan:7", true, 10, 20).verdict, "other edition")
    let other = source + "\n"
    refused(cleanup_apply_consume(approved_apply(source), other, subject, "plan:7", 11, true), "changed source")
    let renamed = replace_first(source, "include_trash", "include_all")
    refused(cleanup_preview_issue(renamed, subject, true, true, 10, 20).verdict, "changed argument")
end fn

fn main() -> i32
    require(arg_count() == 1, "supply the cleanup declaration")
    let source = from_bytes(read_regular_bytes(arg(0), 65536).unwrap())
    check_preview(source)
    check_apply(source)
    check_contract(source)
    println("Cleanup admission passed for preview, scope, actor, generation, attendance and replay")
    return 0
end fn
