# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.admission

import nil.std.core
import nil.std.nildata
import nil.std.text
import anomalous.application
import anomalous.warrant

# Trusted host state. A session ID denotes one authentication incarnation.
# A target generation changes before the underlying resource can be reused.
pub struct admission_subject
    principal_id: text
    session_id: text
    actor: i64
    context_id: text
    instance_id: text
    target_id: text
    target_generation: i64
end struct

# One specific operation already approved by host policy. Never populate
# capabilities by copying the requests in a package or an invocation plan.
pub struct admission_rule
    package_id: text
    package_version: text
    module_id: text
    verb_id: text
    capabilities: array<text>
    gives: text
    consequence: i64
end struct

# The host retains this object. Class aliases share one terminal state.
# No caller-owned argument object, policy array or plan is retained.
pub class admission
    source: text
    subject: admission_subject
    module_id: text
    verb_id: text
    arguments: text
    consequence: i64
    issued: i64
    expires: i64
    live: bool
end class

pub struct admission_result
    verdict: Verdict
    grant: admission
end struct

fn decision(ok: bool, reason: text) -> Verdict
    return Verdict { allowed: ok, because: reason, grantable: false, remedy: "" }
end fn

fn identity_part(id: text) -> bool
    if id.len() == 0 or id.len() > 128 then return false end if
    let valid = full_match(compile_pattern("[A-Za-z0-9][A-Za-z0-9._:-]*").unwrap(), id)
    if valid.is_error() then return false end if
    return valid.unwrap().is_some()
end fn

fn valid_subject(who: admission_subject) -> bool
    return (who.actor == actor_person or who.actor == actor_agent) and
        identity_part(who.principal_id) and identity_part(who.session_id) and
        identity_part(who.context_id) and identity_part(who.instance_id) and
        identity_part(who.target_id) and who.target_generation > 0
end fn

fn same_subject(a: admission_subject, b: admission_subject) -> bool
    return a.principal_id == b.principal_id and a.session_id == b.session_id and
        a.actor == b.actor and a.context_id == b.context_id and a.instance_id == b.instance_id and
        a.target_id == b.target_id and a.target_generation == b.target_generation
end fn

# The planner has already deduplicated the union of module and verb claims.
# Each must occur exactly once in the host rule, in any order.
fn same_claims(claims: array<text>, approved: array<text>) -> bool
    if claims.len() != approved.len() then return false end if
    for claim in claims
        let mut count: i64 = 0
        for right in approved
            if right == claim then count = count + 1 end if
        end for
        if count != 1 then return false end if
    end for
    return true
end fn

fn check_rule(source: text, who: admission_subject, rule: admission_rule,
              args: Value, now: i64, expires: i64) -> text
    if not valid_subject(who) then return "Invalid principal, session or target." end if
    if now < 0 or expires <= now then return "Invalid approval lifetime." end if
    if consequence_name(rule.consequence) == "unknown" then return "Unknown consequence." end if
    let opened = open_application(source)
    if opened.is_error() then return "Invalid application declaration." end if
    let app = opened.unwrap()
    let owner = plan_module(app, rule.module_id, who.context_id, who.instance_id)
    if owner.is_error() then return "Unknown module or placement." end if
    if owner.unwrap().package_id != rule.package_id or owner.unwrap().package_version != rule.package_version then
        return "Package edition differs from host policy."
    end if
    let planned = plan_invocation(app, rule.module_id, rule.verb_id, who.context_id, who.instance_id)
    if planned.is_error() then return "The module does not offer that action." end if
    let plan = planned.unwrap()
    if plan.needs_port then return "This host cannot authorize a live port." end if
    if plan.gives != rule.gives or not same_claims(plan.requires, rule.capabilities) then
        return "The operation differs from the approved contract."
    end if
    if not matches_arguments(app, rule.module_id, rule.verb_id, args) then
        return "The arguments do not match the declared action."
    end if
    return ""
end fn

# Host only, after an independent policy or person has authorized this exact
# action. Failure returns a permanently closed handle alongside the reason.
pub fn issue_admission(source: text, subject: admission_subject, rule: admission_rule,
                       arguments: Value, now: i64, expires: i64) -> admission_result
    let snapshot = admission_subject {
        principal_id: subject.principal_id, session_id: subject.session_id, actor: subject.actor,
        context_id: subject.context_id, instance_id: subject.instance_id,
        target_id: subject.target_id, target_generation: subject.target_generation
    }
    let mut grant = admission {
        source: "", subject: snapshot, module_id: rule.module_id, verb_id: rule.verb_id,
        arguments: "", consequence: rule.consequence, issued: now, expires: expires, live: false
    }
    let problem = check_rule(source, subject, rule, arguments, now, expires)
    if problem != "" then
        return admission_result { verdict: decision(false, problem), grant: grant }
    end if
    let encoded = to_json(arguments)
    if encoded.is_error() or encoded.unwrap().len() > 65536 then
        return admission_result { verdict: decision(false, "Cannot retain the approved arguments."), grant: grant }
    end if
    grant.arguments = encoded.unwrap()
    grant.source = source
    grant.live = true
    return admission_result { verdict: decision(true, "One use approved by the host."), grant: grant }
end fn

pub fn revoke_admission(grant: admission) -> bool
    let mut held = grant
    let was_live = held.live
    held.live = false
    held.arguments = ""
    held.source = ""
    return was_live
end fn

# Serialize with the host's session and target changes. Resolve all live
# inputs again and dispatch only the checked operation in the same turn.
# Every attempt consumes the approval, including an unsuccessful attempt.
pub fn consume_admission(grant: admission, source: text, subject: admission_subject,
                         module_id: text, verb_id: text, arguments: Value,
                         now: i64, attended: bool) -> Verdict
    let expected_source = grant.source
    let expected_arguments = grant.arguments
    if not revoke_admission(grant) then return decision(false, "Approval is closed.") end if
    if now < grant.issued or now >= grant.expires then
        return decision(false, "Approval is outside its lifetime.")
    end if
    if not same_subject(grant.subject, subject) then
        return decision(false, "Caller, session, placement or target changed.")
    end if
    if grant.module_id != module_id or grant.verb_id != verb_id or source != expected_source then
        return decision(false, "Application edition or action changed.")
    end if
    if not attended and not unattended_may(grant.consequence) then
        return decision(false, "This action requires a person present.")
    end if
    let encoded = to_json(arguments)
    if encoded.is_error() or encoded.unwrap() != expected_arguments then
        return decision(false, "Action arguments changed.")
    end if
    return decision(true, "The host consumed one matching approval.")
end fn
