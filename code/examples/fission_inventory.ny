# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.fission_inventory

import nil.std.core
import nil.std.system
import nil.std.io
import nil.std.nildata
import anomalous.admission
import anomalous.warrant
import anomalous.desk
import anomalous.reactor
import anomalous.inventory

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn destination() -> reactor_target
    let tab = desk_tab { id: "workbench", title: "Workspace", application: "", package_id: "",
        view_id: "", personal: true, action_id: "", action_title: "" }
    let strip = add_desk(empty_strip(), tab).unwrap()
    let desk = inspect_desk(strip, 0, 0, [], [], []).unwrap()
    return reactor_target { desk: desk, cell_id: "root", free_cards: 2, free_profiles: 1, unavailable: [] }
end fn

fn check_menu(host: host_inventory, edition: inventory_edition, desk: reactor_target)
    let menu = inventory_palette(host, desk)
    let rows = palette_commands(menu, "")
    let id = edition.package_id
    let expected = ["create." + id, "preset." + id, "place." + id + ".status", "place." + id + ".lifecycle"]
    require(rows.len() == expected.len(), "unexpected command count")
    let mut i: i64 = 0
    for row in rows
        require(row.enabled and row.id == expected[i], "unexpected Fission command")
        i = i + 1
    end for
    # The host holds its private installation fixed for this transaction.
    let current = inventory_package(host, edition).unwrap()
    let plan = resolve_placement(menu, "preset." + id, current, desk).unwrap()
    require(plan.desk_id == desk.desk.tab.id and plan.view_id == "overview" and
        plan.modules.len() == 2 and plan.modules[0] == id + ".status" and
        plan.modules[1] == id + ".lifecycle", "unexpected Fission layout")
    require(palette_commands(menu, "").len() == 0, "selection left a live menu")
end fn

# A simulated host independently approves one attended status read.
# No provider runs and neither placement nor the receipt grants VM access.
fn check_status(host: host_inventory, edition: inventory_edition)
    let who = admission_subject { principal_id: "demo.assistant", session_id: "session-1", actor: actor_agent,
        context_id: "workbench", instance_id: "panel-1", target_id: "guest-1", target_generation: 1 }
    let read = admission_rule { package_id: "org.anomalous.fission", package_version: "v1-rc.1",
        module_id: "org.anomalous.fission.status", verb_id: "status", gives: "string",
        capabilities: ["fission.vm.status.read"], consequence: consequence_outward }
    let args = new_object().unwrap()
    let generation = "guest-binding-1"
    let session = start_inventory_session(host, edition, who, generation, "review-1")
    let request = issue_inventory_admission(session, edition, read, args, 10, 20)
    require(is_allowed(request.verdict), "status request refused")
    let receipt = consume_inventory_admission(session, edition, request, generation, who,
        read.module_id, read.verb_id, args, 11, true)
    require(receipt.allowed and check_inventory_receipt(session, edition, receipt), "missing status receipt")
    let replay = consume_inventory_admission(session, edition, request, generation, who,
        read.module_id, read.verb_id, args, 12, true)
    require(not replay.allowed and replay.sequence == 0, "replayed guest read")
    require(revoke_inventory_session(session) and not check_inventory_receipt(session, edition, receipt),
        "revoked session retained a receipt")

    # Restoring even the same bytes retires pending approvals. Keep the
    # guest, clock window and caller fixed to isolate that transition.
    let prior = start_inventory_session(host, edition, who, generation, "review-2")
    let pending = issue_inventory_admission(prior, edition, read, args, 13, 20)
    require(is_allowed(pending.verdict), "second status request refused")
    require(restore_inventory(host, [edition]).unwrap(), "could not refresh unchanged inventory")
    let stale = consume_inventory_admission(prior, edition, pending, generation, who,
        read.module_id, read.verb_id, args, 14, true)
    require(not stale.allowed and stale.sequence == 0, "approval survived inventory restoration")
    println("Fission status simulation checked receipt validity, replay refusal, session revocation and pending approvals after restore")
end fn

# Arguments come from the trusted test host. It measures the private files
# again for each invocation and keeps the reviewed digest outside the prefix.
# A real host must independently authenticate both installation and approval.
fn main() -> i32
    if arg_count() != 5 then return 2 end if
    let phase = arg(0)
    let edition = inventory_edition {
        package_id: "org.anomalous.fission", package_version: "v1-rc.1",
        store_id: "local", object_id: "fission", object_version: 1,
        artifact_sha256: arg(3), declaration: read_text(arg(2)).unwrap()
    }
    let opened = open_inventory(arg(1), "test.desk", phase == "preview")
    require(opened.status == "ok", "inventory unavailable")
    let host = opened.host
    let desk = destination()
    let reviewed = arg(4)
    require(palette_commands(inventory_palette(host, desk), "").len() == 0, "unverified menu on open")
    if phase == "preview" then
        let proposal = plan_inventory(host, 0, [edition]).unwrap()
        require(proposal.revision == 1 and inspect_inventory(host).unwrap().revision == 0, "preview committed")
        require(palette_commands(inventory_palette(host, desk), "").len() == 0, "preview exposed commands")
        println(proposal.digest)
    else if phase == "refuse" then
        let refused = activate_inventory(host, 0, reviewed, [edition])
        require(refused.is_error() and refused.unwrap_error() == "approval_mismatch", "expected stale approval")
        require(palette_commands(inventory_palette(host, desk), "").len() == 0, "refused menu exposed")
    else if phase == "activate" then
        require(activate_inventory(host, 0, reviewed, [edition]).unwrap() == 1, "activation failed")
        check_menu(host, edition, desk)
        check_status(host, edition)
    else if phase == "changed" then
        let refused = restore_inventory(host, [edition])
        require(refused.is_error() and refused.unwrap_error() == "edition_mismatch", "expected a changed installation")
        require(palette_commands(inventory_palette(host, desk), "").len() == 0, "changed package exposed")
    else if phase == "restore" then
        let snapshot = inspect_inventory(host).unwrap()
        require(snapshot.revision == 1 and snapshot.digest == reviewed and snapshot.entries.len() == 1,
            "unexpected durable record")
        let entry = snapshot.entries[0]
        require(entry.package_id == edition.package_id and entry.package_version == edition.package_version and
            entry.artifact_sha256 == edition.artifact_sha256, "unexpected installed edition")
        require(restore_inventory(host, [edition]).unwrap(), "could not restore the reviewed installation")
        check_menu(host, edition, desk)
    else
        return 2
    end if
    require(close_inventory(host).unwrap(), "inventory close failed")
    return 0
end fn
