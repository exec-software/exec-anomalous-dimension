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

fn snapshot_subject(subject: admission_subject) -> admission_subject
    return admission_subject {
        principal_id: subject.principal_id, session_id: subject.session_id, actor: subject.actor,
        context_id: subject.context_id, instance_id: subject.instance_id,
        target_id: subject.target_id, target_generation: subject.target_generation
    }
end fn

# Host only, after an independent policy or person has authorized this exact
# action. Failure returns a permanently closed handle alongside the reason.
pub fn issue_admission(source: text, subject: admission_subject, rule: admission_rule,
                       arguments: Value, now: i64, expires: i64) -> admission_result
    let snapshot = snapshot_subject(subject)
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

# The host supplies fresh opaque identifiers for each guest incarnation
# and each binding. Only the latter may be public.
pub class admission_session
    subject: admission_subject
    generation: text
    tag: text
    active: bool
    sequence: i64
    pending: admission
    recorded: bool
    allowed: bool
end class

pub struct admission_request
    tag: text
    sequence: i64
    verdict: Verdict
end struct

pub struct admission_receipt
    tag: text
    sequence: i64
    allowed: bool
end struct

fn valid_binding_id(subject: admission_subject, id: text) -> bool
    return identity_part(id) and id != subject.principal_id and id != subject.session_id and
        id != subject.context_id and id != subject.instance_id and id != subject.target_id and
        id != Convert.i64_to_text(subject.target_generation)
end fn

pub fn start_admission_session(subject: admission_subject, generation: text, tag: text) -> admission_session
    let valid = valid_subject(subject) and generation != tag and
        valid_binding_id(subject, generation) and valid_binding_id(subject, tag)
    let pending = admission {
        source: "", subject: snapshot_subject(subject), module_id: "", verb_id: "",
        arguments: "", consequence: 0, issued: 0, expires: 0, live: false
    }
    return admission_session {
        subject: snapshot_subject(subject), generation: generation, tag: tag, active: valid,
        sequence: 0, pending: pending, recorded: false, allowed: false
    }
end fn

pub fn revoke_admission_session(session: admission_session) -> bool
    let mut held = session
    let active = held.active
    held.active = false
    held.recorded = false
    held.allowed = false
    held.generation = ""
    revoke_admission(held.pending)
    return active
end fn

# A host can bind other resources to the same authentication lifetime.
# Resolving a binding neither issues nor consumes an action approval.
fn current_generation(session: admission_session, generation: text) -> bool
    if not session.active then return false end if
    if generation == session.generation then return true end if
    revoke_admission_session(session)
    return false
end fn

pub fn admission_session_current(session: admission_session, generation: text,
                                 subject: admission_subject) -> bool
    return current_generation(session, generation) and same_subject(session.subject, subject)
end fn

# Replace the previous request even when preparing the new one fails.
pub fn issue_session_admission(session: admission_session, source: text, rule: admission_rule,
                               arguments: Value, now: i64, expires: i64) -> admission_request
    let mut held = session
    if not held.active or held.sequence == 9223372036854775807 then
        revoke_admission_session(held)
        return admission_request { tag: "", sequence: 0, verdict: decision(false, "Session is closed.") }
    end if
    held.recorded = false
    held.allowed = false
    revoke_admission(held.pending)
    let result = issue_admission(source, held.subject, rule, arguments, now, expires)
    if not result.verdict.allowed then
        return admission_request { tag: "", sequence: 0, verdict: result.verdict }
    end if
    held.pending = result.grant
    held.sequence = held.sequence + 1
    return admission_request { tag: held.tag, sequence: held.sequence, verdict: result.verdict }
end fn

# Wrong references never spend a newer approval. The current generation
# comes from the provider. Losing that binding retires the whole session.
pub fn consume_session_admission(session: admission_session, request: admission_request,
                                 generation: text, source: text, subject: admission_subject,
                                 module_id: text, verb_id: text, arguments: Value,
                                 now: i64, attended: bool) -> admission_receipt
    let empty = admission_receipt { tag: "", sequence: 0, allowed: false }
    let mut held = session
    if not current_generation(held, generation) then return empty end if
    if request.tag != held.tag or request.sequence != held.sequence or not held.pending.live then
        return empty
    end if
    let verdict = consume_admission(held.pending, source, subject, module_id, verb_id, arguments, now, attended)
    held.allowed = verdict.allowed
    held.recorded = true
    return admission_receipt { tag: held.tag, sequence: held.sequence, allowed: held.allowed }
end fn

# This is an online history check only. A matching denial is valid too.
# No receipt can be redeemed or used to dispatch another operation.
pub fn check_admission_receipt(session: admission_session, receipt: admission_receipt) -> bool
    return session.active and session.recorded and receipt.tag == session.tag and
        receipt.sequence == session.sequence and receipt.allowed == session.allowed
end fn
