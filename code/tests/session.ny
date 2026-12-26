# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.session
import nil.std.core
import nil.std.io
import nil.std.nildata
import anomalous.admission
import anomalous.warrant

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn writer(session_id: text, generation: i64) -> admission_subject
    return admission_subject {
        principal_id: "writer", session_id: session_id, actor: actor_person,
        context_id: "desk", instance_id: "export-1", target_id: "note-1",
        target_generation: generation
    }
end fn

fn export_rule() -> admission_rule
    return admission_rule {
        package_id: "example.studio", package_version: "1.0.0",
        module_id: "example.studio.export", verb_id: "export-text",
        capabilities: ["note.read", "text.export"], gives: "text/plain",
        consequence: consequence_outward
    }
end fn

fn open_host(tag: text) -> admission_session
    return start_admission_session(writer("session-1", 3), "generation-1", tag)
end fn

fn request_export(host: admission_session, source: text) -> admission_request
    let request = issue_session_admission(host, source, export_rule(), new_object().unwrap(), 10, 20)
    require(is_allowed(request.verdict) and request.sequence > 0 and request.tag != "", "issue export")
    return request
end fn

fn spend(host: admission_session, request: admission_request, source: text,
         who: admission_subject, tick: i64) -> admission_receipt
    return consume_session_admission(host, request, "generation-1", source, who,
        "example.studio.export", "export-text", new_object().unwrap(), tick, true)
end fn

fn use_export(host: admission_session, request: admission_request, source: text) -> admission_receipt
    return spend(host, request, source, writer("session-1", 3), 10)
end fn

fn empty_denial(host: admission_session, receipt: admission_receipt)
    require(not receipt.allowed and receipt.tag == "" and receipt.sequence == 0, "disclosed receipt")
    require(not check_admission_receipt(host, receipt), "empty receipt verified")
end fn

fn refused_issue(host: admission_session, request: admission_request, source: text)
    require(not is_allowed(request.verdict) and request.sequence == 0 and request.tag == "", "unexpected approval")
    empty_denial(host, use_export(host, request, source))
end fn

fn check_references(source: text)
    let host = open_host("audit-1")
    let alias = host
    let other = open_host("audit-2")
    let first = request_export(host, source)
    let copied = first
    let second = request_export(other, source)
    require(first.sequence == second.sequence and first.tag != second.tag, "session isolation fixture")
    empty_denial(other, use_export(other, copied, source))
    let receipt = use_export(alias, copied, source)
    require(receipt.allowed and receipt.tag == "audit-1" and receipt.sequence == first.sequence, "receipt identity")
    require(check_admission_receipt(host, receipt), "receipt missing from original session")
    empty_denial(host, use_export(host, first, source))
    require(check_admission_receipt(alias, receipt), "replay displaced latest receipt")
    let independent = use_export(other, second, source)
    require(independent.allowed, "foreign request spent pending approval")
    require(not check_admission_receipt(other, receipt), "foreign receipt verified")
    let changed = admission_receipt { tag: receipt.tag, sequence: receipt.sequence, allowed: false }
    require(not check_admission_receipt(host, changed), "altered outcome verified")

    let superseded = request_export(host, source)
    require(not check_admission_receipt(alias, receipt), "old receipt survived reissue")
    let next = request_export(alias, source)
    require(next.sequence > superseded.sequence, "reused request sequence")
    empty_denial(alias, use_export(alias, superseded, source))
    let latest = use_export(host, next, source)
    require(latest.allowed and check_admission_receipt(alias, latest), "stale request spent new approval")
    require(revoke_admission_session(alias) and not revoke_admission_session(host), "double revocation")
    require(not check_admission_receipt(host, latest), "revoked receipt verified")
    require(check_admission_receipt(other, independent), "revocation crossed sessions")
end fn

fn check_denial(source: text, who: admission_subject, tick: i64)
    let host = open_host("audit-denial")
    let pending = request_export(host, source)
    let denied = spend(host, pending, source, who, tick)
    require(not denied.allowed and denied.tag == pending.tag and denied.sequence == pending.sequence,
            "denial lost its reference")
    require(check_admission_receipt(host, denied), "matching denial unverifiable")
    let forged = admission_receipt { tag: denied.tag, sequence: denied.sequence, allowed: true }
    require(not check_admission_receipt(host, forged), "denial rewritten as approval")
    empty_denial(host, use_export(host, pending, source))
    require(check_admission_receipt(host, denied), "replay displaced denial")
end fn

fn check_invalidation(source: text)
    let host = open_host("audit-check")
    let pending = request_export(host, source)
    let args = new_object().unwrap()
    let mut incomplete = export_rule()
    incomplete.capabilities = ["note.read"]
    refused_issue(host, issue_session_admission(host, source, incomplete, args, 10, 20), source)
    empty_denial(host, use_export(host, pending, source))
    let valid = request_export(host, source)
    let receipt = use_export(host, valid, source)
    require(receipt.allowed, "failed issue closed session")
    refused_issue(host, issue_session_admission(host, source, export_rule(), args, 10, 10), source)
    require(not check_admission_receipt(host, receipt), "failed issue kept previous receipt")

    let cancelled = request_export(host, source)
    require(revoke_admission_session(host), "revoke pending request")
    empty_denial(host, use_export(host, cancelled, source))
    refused_issue(host, issue_session_admission(host, source, export_rule(), args, 10, 20), source)

    let stale = open_host("audit-stale")
    let previous = request_export(stale, source)
    empty_denial(stale, consume_session_admission(stale, previous, "generation-2", source,
        writer("session-1", 3), "example.studio.export", "export-text", args, 11, true))
    empty_denial(stale, use_export(stale, previous, source))
    refused_issue(stale, issue_session_admission(stale, source, export_rule(), args, 10, 20), source)
    require(not revoke_admission_session(stale), "wrong generation left session active")
end fn

fn refused_binding(source: text, generation: text, tag: text)
    let host = start_admission_session(writer("session-1", 3), generation, tag)
    let request = issue_session_admission(host, source, export_rule(), new_object().unwrap(), 10, 20)
    refused_issue(host, request, source)
    require(not revoke_admission_session(host), "invalid session was live")
end fn

fn check_binding_ids(source: text)
    refused_binding(source, "generation-1", "generation-1")
    for id in ["", "writer", "session-1", "desk", "export-1", "note-1", "3"]
        refused_binding(source, id, "audit-separate")
        refused_binding(source, "generation-1", id)
    end for
    # Unrelated numeric identifiers are still valid.
    let host = start_admission_session(writer("session-1", 3), "41", "42")
    require(revoke_admission_session(host), "distinct binding IDs were refused")
end fn

fn check_session_boundary(source: text)
    let mut person = writer("session-1", 3)
    let host = start_admission_session(person, "generation-1", "audit-copy")
    person.actor = actor_agent
    let request = request_export(host, source)
    let receipt = use_export(host, request, source)
    require(receipt.allowed, "session retained mutable subject")
    check_denial(source, person, 10)
    let mut exhausted = open_host("audit-exhausted")
    exhausted.sequence = 9223372036854775806
    let last = request_export(exhausted, source)
    require(last.sequence == 9223372036854775807, "last sequence")
    refused_issue(exhausted, issue_session_admission(exhausted, source, export_rule(),
                  new_object().unwrap(), 10, 20), source)
    empty_denial(exhausted, use_export(exhausted, last, source))
    require(not revoke_admission_session(exhausted), "counter overflow left session open")
end fn

fn main() -> i32
    let source = read_text("code/examples/studio.nildata").unwrap()
    check_references(source)
    check_denial(source, writer("session-2", 3), 11)
    check_denial(source, writer("session-1", 4), 11)
    check_denial(source, writer("session-1", 3), 9)
    check_denial(source, writer("session-1", 3), 20)
    check_invalidation(source)
    check_binding_ids(source)
    check_session_boundary(source)
    println("Hosted admission session and receipt checks passed")
    return 0
end fn
