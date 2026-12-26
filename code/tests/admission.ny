# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.admission
import nil.std.core
import nil.std.io
import nil.std.nildata
import nil.std.text
import anomalous.admission
import anomalous.warrant

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn writer() -> admission_subject
    return admission_subject {
        principal_id: "author", session_id: "session-7", actor: actor_person,
        context_id: "desk", instance_id: "export-1", target_id: "note-2", target_generation: 3
    }
end fn

fn export_rule() -> admission_rule
    return admission_rule {
        package_id: "example.studio", package_version: "1.0.0",
        module_id: "example.studio.export", verb_id: "export-text",
        capabilities: ["text.export", "note.read"], gives: "text/plain",
        consequence: consequence_outward
    }
end fn

fn approved(source: text) -> admission
    let result = issue_admission(source, writer(), export_rule(), new_object().unwrap(), 10, 20)
    require(is_allowed(result.verdict) and not is_grantable(result.verdict), "issue export")
    return result.grant
end fn

fn spend(grant: admission, source: text, subject: admission_subject, tick: i64) -> Verdict
    return consume_admission(grant, source, subject, "example.studio.export", "export-text",
                             new_object().unwrap(), tick, true)
end fn

fn refused(verdict: Verdict, reason: text)
    require(not is_allowed(verdict) and not is_grantable(verdict) and verdict.because != "", reason)
end fn

fn invalid_rule(source: text, rule: admission_rule)
    let result = issue_admission(source, writer(), rule, new_object().unwrap(), 10, 20)
    refused(result.verdict, "bad policy accepted")
    refused(spend(result.grant, source, writer(), 12), "failed issue returned usable handle")
end fn

fn changed_caller(source: text, who: admission_subject)
    let grant = approved(source)
    refused(spend(grant, source, who, 12), "different caller or target")
    refused(spend(grant, source, writer(), 12), "mismatched attempt left live grant")
end fn

fn check_identity(source: text)
    let mut who = writer()
    who.principal_id = "other"
    changed_caller(source, who)
    who = writer()
    who.session_id = "session-8"
    changed_caller(source, who)
    who = writer()
    who.actor = actor_agent
    changed_caller(source, who)
    who = writer()
    who.context_id = "review"
    changed_caller(source, who)
    who = writer()
    who.instance_id = "export-2"
    changed_caller(source, who)
    who = writer()
    who.target_id = "note-3"
    changed_caller(source, who)
    who = writer()
    who.target_generation = 4
    changed_caller(source, who)
    let args = new_object().unwrap()
    who = writer()
    who.target_generation = 0
    refused(issue_admission(source, who, export_rule(), args, 10, 20).verdict, "zero generation")
    who = writer()
    who.principal_id = ""
    refused(issue_admission(source, who, export_rule(), args, 10, 20).verdict, "missing identity")
    who = writer()
    who.actor = actor_host
    refused(issue_admission(source, who, export_rule(), args, 10, 20).verdict, "host impersonation")
    who.actor = 99
    refused(issue_admission(source, who, export_rule(), args, 10, 20).verdict, "unknown actor")

    # A caller-owned record must not alter the identity retained by the host.
    who = writer()
    let result = issue_admission(source, who, export_rule(), args, 10, 20)
    require(is_allowed(result.verdict), "snapshot")
    who.target_generation = 8
    refused(spend(result.grant, source, who, 11), "mutable subject alias")
end fn

fn check_policy(source: text)
    let mut rule = export_rule()
    rule.capabilities = ["note.read"]
    invalid_rule(source, rule)
    rule.capabilities = ["text.export"]
    invalid_rule(source, rule)
    rule.capabilities = ["note.read", "note.read"]
    invalid_rule(source, rule)
    rule.capabilities = ["text.export", "note.read", "draft.clear"]
    invalid_rule(source, rule)
    rule = export_rule()
    rule.package_version = "2"
    invalid_rule(source, rule)
    rule = export_rule()
    rule.package_id = "other"
    invalid_rule(source, rule)
    rule = export_rule()
    rule.gives = "number"
    invalid_rule(source, rule)
    rule = export_rule()
    rule.consequence = 99
    invalid_rule(source, rule)
    invalid_rule("", export_rule())
    let port = replace_first(source, "capabilities is an array", "requiresPort is true\n        capabilities is an array")
    require(port != source, "missing port fixture")
    invalid_rule(port, export_rule())
end fn

fn check_arguments()
    let source = read_text("code/examples/tools.nildata").unwrap()
    let rule = admission_rule {
        package_id: "example.tools", package_version: "1", module_id: "example.tools.count",
        verb_id: "count", capabilities: [], gives: "number", consequence: consequence_arrangement
    }
    let args = from_json("{\"body\":\"first\"}").unwrap()
    let valid = issue_admission(source, writer(), rule, args, 5, 10)
    require(is_allowed(valid.verdict), "approved arguments")
    let modified = from_json("{\"body\":\"second\"}").unwrap()
    refused(consume_admission(valid.grant, source, writer(), rule.module_id, rule.verb_id,
                              modified, 6, true), "argument substitution")
    let wrong = from_json("{\"body\":true}").unwrap()
    refused(issue_admission(source, writer(), rule, wrong, 5, 10).verdict, "wrong argument type")
    let repeat = issue_admission(source, writer(), rule, args, 5, 10)
    require(is_allowed(consume_admission(repeat.grant, source, writer(), rule.module_id,
        rule.verb_id, args, 5, true)), "identical arguments")
end fn

fn main() -> i32
    let source = read_text("code/examples/studio.nildata").unwrap()
    let who = writer()
    let rule = export_rule()
    let args = new_object().unwrap()
    let once = approved(source)
    let alias = once
    require(is_allowed(spend(once, source, who, 10)), "inclusive start")
    refused(spend(alias, source, who, 11), "alias replay")
    require(not revoke_admission(once), "already spent")
    let cancelled = approved(source)
    require(revoke_admission(cancelled) and not revoke_admission(cancelled), "repeated revocation")
    refused(spend(cancelled, source, who, 11), "withdrawn approval")
    refused(spend(approved(source), source, who, 9), "clock rollback")
    refused(spend(approved(source), source, who, 20), "exclusive expiry")
    refused(issue_admission(source, who, rule, args, 10, 10).verdict, "empty lifetime")
    refused(issue_admission(source, who, rule, args, -1, 10).verdict, "negative clock")
    let changed = replace_first(source, "Studio", "Another Studio")
    refused(spend(approved(source), changed, who, 11), "changed declaration with same version")
    refused(consume_admission(approved(source), source, who, rule.module_id, "clear", args, 11, true), "wrong verb")
    refused(consume_admission(approved(source), source, who, "example.studio.editor", rule.verb_id, args, 11, true), "wrong module")
    refused(consume_admission(approved(source), source, who, rule.module_id, rule.verb_id, args, 11, false), "lost attendance")
    check_identity(source)
    check_policy(source)
    check_arguments()
    println("Hosted approval, identity, target, expiry, revocation and replay checks passed")
    return 0
end fn
