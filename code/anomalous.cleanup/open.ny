# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.cleanup

import nil.std.core
import nil.std.nildata
import nil.std.text
import anomalous.admission
import anomalous.warrant

# Trusted host only. Keep these contracts independent of the provider's
# declaration. A preview grants no right to change the selected storage.
const storage_module: text = "org.anomalous.cleanup.storage"

fn preview_rule() -> admission_rule
    return admission_rule {
        package_id: "org.anomalous.cleanup", package_version: "v1-rc.1",
        module_id: storage_module, verb_id: "preview",
        capabilities: ["cleanup.storage.preview"], gives: "string",
        consequence: consequence_arrangement
    }
end fn

fn apply_rule() -> admission_rule
    return admission_rule {
        package_id: "org.anomalous.cleanup", package_version: "v1-rc.1",
        module_id: storage_module, verb_id: "apply",
        capabilities: ["cleanup.storage.apply"], gives: "string",
        consequence: consequence_destructive
    }
end fn

fn denied(reason: text) -> Verdict
    return Verdict { allowed: false, because: reason, grantable: false, remedy: "" }
end fn

fn declined(subject: admission_subject, reason: text) -> admission_result
    let closed = admission {
        source: "", subject: subject, module_id: "", verb_id: "", arguments: "",
        consequence: consequence_destructive, issued: 0, expires: 0, live: false
    }
    return admission_result { verdict: denied(reason), grant: closed }
end fn

fn preview_arguments(include_trash: bool) -> Value
    return object_set(new_object().unwrap(), "include_trash", boolean_value(include_trash).unwrap()).unwrap()
end fn

fn valid_ticket(ticket: text) -> bool
    if ticket.len() == 0 or ticket.len() > 128 then return false end if
    let found = full_match(compile_pattern("[A-Za-z0-9][A-Za-z0-9._:-]*").unwrap(), ticket)
    if found.is_error() then return false end if
    return found.unwrap().is_some()
end fn

fn apply_arguments(ticket: text) -> Value
    return object_set(new_object().unwrap(), "ticket", string_value(ticket).unwrap()).unwrap()
end fn

# Approved means the host independently authorized this explicit request,
# including its trash selection. Never take this bit from the requester.
pub fn cleanup_preview_issue(source: text, subject: admission_subject, include_trash: bool,
                             approved: bool, now: i64, expires: i64) -> admission_result
    if not approved then return declined(subject, "Preview was not approved.") end if
    return issue_admission(source, subject, preview_rule(), preview_arguments(include_trash), now, expires)
end fn

pub fn cleanup_preview_consume(grant: admission, source: text, subject: admission_subject,
                               include_trash: bool, now: i64, attended: bool) -> Verdict
    return consume_admission(grant, source, subject, storage_module, "preview",
                             preview_arguments(include_trash), now, attended)
end fn

# The provider must resolve this ticket against a live, immutable preview
# owned by the same subject. A well-formed reference conveys no authority.
pub fn cleanup_apply_issue(source: text, subject: admission_subject, ticket: text,
                           approved: bool, now: i64, expires: i64) -> admission_result
    if not approved then return declined(subject, "Cleanup was not approved.") end if
    if not valid_ticket(ticket) then return declined(subject, "Invalid cleanup ticket.") end if
    return issue_admission(source, subject, apply_rule(), apply_arguments(ticket), now, expires)
end fn

pub fn cleanup_apply_consume(grant: admission, source: text, subject: admission_subject,
                             ticket: text, now: i64, attended: bool) -> Verdict
    if not valid_ticket(ticket) or grant.consequence != consequence_destructive then
        revoke_admission(grant)
        return denied("Expected a cleanup ticket and a destructive approval.")
    end if
    return consume_admission(grant, source, subject, storage_module, "apply",
                             apply_arguments(ticket), now, attended)
end fn
