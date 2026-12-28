# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.covenant

import nil.std.core
import nil.std.nildata
import nil.std.text
import anomalous.admission
import anomalous.warrant

# The host binds target_id and target_generation to the live environment.
# Only the public wrappers select a verb. The declaration cannot set policy.
const environment_module: text = "org.anomalous.covenant.environment"

fn environment_rule(verb: text) -> admission_rule
    let mut effect = consequence_execute
    if verb == "check" then effect = consequence_arrangement end if
    return admission_rule {
        package_id: "org.anomalous.covenant", package_version: "v1-rc.1",
        module_id: environment_module, verb_id: verb,
        capabilities: ["covenant.environment." + verb], gives: "string",
        consequence: effect
    }
end fn

fn denied(reason: text) -> Verdict
    return Verdict { allowed: false, because: reason, grantable: false, remedy: "" }
end fn

fn declined(subject: admission_subject, reason: text) -> admission_result
    let closed = admission {
        source: "", subject: subject, module_id: "", verb_id: "", arguments: "",
        consequence: consequence_execute, issued: 0, expires: 0, live: false
    }
    return admission_result { verdict: denied(reason), grant: closed }
end fn

fn valid_digest(digest: text) -> bool
    if digest.len() != 64 then return false end if
    let mut i: i64 = 0
    while i < 64
        let ch = byte_at(digest, i)
        if not ((ch >= 48 and ch <= 57) or (ch >= 97 and ch <= 102)) then return false end if
        i = i + 1
    end while
    return true
end fn

fn plan_arguments(digest: text) -> Value
    return object_set(new_object().unwrap(), "plan_digest", string_value(digest).unwrap()).unwrap()
end fn

# Read local metadata only. No approval to fetch, stage or activate.
pub fn covenant_check_issue(source: text, subject: admission_subject, approved: bool,
                            now: i64, expires: i64) -> admission_result
    if not approved then return declined(subject, "Environment check was not approved.") end if
    return issue_admission(source, subject, environment_rule("check"), new_object().unwrap(), now, expires)
end fn

pub fn covenant_check_consume(grant: admission, source: text, subject: admission_subject,
                              now: i64, attended: bool) -> Verdict
    return consume_admission(grant, source, subject, environment_module, "check",
                             new_object().unwrap(), now, attended)
end fn

# approved comes from independent host policy for this exact transition.
fn issue_change(source: text, subject: admission_subject, verb: text, plan_digest: text,
                approved: bool, now: i64, expires: i64) -> admission_result
    if not approved then return declined(subject, "Environment change was not approved.") end if
    if not valid_digest(plan_digest) then return declined(subject, "Invalid plan digest.") end if
    return issue_admission(source, subject, environment_rule(verb), plan_arguments(plan_digest), now, expires)
end fn

# Recompute the plan under the provider lock before consuming. An invalid
# attempt spends the grant even if we cannot encode the arguments.
fn consume_change(grant: admission, source: text, subject: admission_subject, verb: text,
                  plan_digest: text, now: i64, attended: bool) -> Verdict
    if not valid_digest(plan_digest) or grant.consequence != consequence_execute then
        revoke_admission(grant)
        return denied("Expected a reviewed package plan and an execution approval.")
    end if
    return consume_admission(grant, source, subject, environment_module, verb,
                             plan_arguments(plan_digest), now, attended)
end fn

pub fn covenant_update_issue(source: text, subject: admission_subject, plan_digest: text,
                             approved: bool, now: i64, expires: i64) -> admission_result
    return issue_change(source, subject, "update", plan_digest, approved, now, expires)
end fn

pub fn covenant_update_consume(grant: admission, source: text, subject: admission_subject,
                               plan_digest: text, now: i64, attended: bool) -> Verdict
    return consume_change(grant, source, subject, "update", plan_digest, now, attended)
end fn

pub fn covenant_rollback_issue(source: text, subject: admission_subject, plan_digest: text,
                               approved: bool, now: i64, expires: i64) -> admission_result
    return issue_change(source, subject, "rollback", plan_digest, approved, now, expires)
end fn

pub fn covenant_rollback_consume(grant: admission, source: text, subject: admission_subject,
                                 plan_digest: text, now: i64, attended: bool) -> Verdict
    return consume_change(grant, source, subject, "rollback", plan_digest, now, attended)
end fn
