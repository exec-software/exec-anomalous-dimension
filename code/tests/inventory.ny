# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.inventory

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.desk
import anomalous.reactor
import anomalous.inventory
import anomalous.admission
import anomalous.warrant
import nil.std.nildata

const scope: text = "test.desk"
const layout: text = "preset.example.studio"

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

# These files stand in for two independently measured Studio builds.
# Keep the application version and declaration unchanged across replacement.
fn digest(path: text) -> text
    return sha256_hex(read_regular_bytes(path, 65536).unwrap()).unwrap()
end fn

fn studio(version: i64) -> inventory_edition
    let image = if version == 1 then "code/examples/workbench.ny" else "code/examples/settings.matrix" end if
    return inventory_edition { package_id: "example.studio", package_version: "1.0.0", store_id: "local",
        object_id: "studio", object_version: version, artifact_sha256: digest(image),
        declaration: read_text("code/examples/studio.nildata").unwrap() }
end fn

fn tools() -> inventory_edition
    return inventory_edition { package_id: "example.tools", package_version: "1", store_id: "local",
        object_id: "tools", object_version: 1, artifact_sha256: digest("code/examples/tools.ny"),
        declaration: read_text("code/examples/tools.nildata").unwrap() }
end fn

fn target() -> reactor_target
    let tab = desk_tab { id: "desk", title: "Desk", application: "", package_id: "",
        view_id: "", action_id: "", action_title: "", personal: true }
    let desk = inspect_desk(add_desk(empty_strip(), tab).unwrap(), 0, 0, [], [], []).unwrap()
    return reactor_target { desk: desk, cell_id: "root", free_cards: 2, free_profiles: 1, unavailable: [] }
end fn

fn quiet(host: host_inventory)
    require(palette_commands(inventory_palette(host, target()), "").len() == 0, "inactive menu")
end fn

fn check_initial(host: host_inventory, app: inventory_edition, tool: inventory_edition)
    let initial = inspect_inventory(host).unwrap()
    require(initial.scope_id == scope and initial.revision == 0 and initial.entries.len() == 0, "new inventory")
    quiet(host)
    let invalid = studio(1)
    invalid.object_id = "../studio"
    require(plan_inventory(host, 0, [invalid]).is_error(), "object path")
    invalid.object_id = "studio"
    invalid.artifact_sha256 = "bad"
    require(plan_inventory(host, 0, [invalid]).is_error(), "invalid measurement")
    require(plan_inventory(host, 0, [app, app]).is_error(), "duplicate package")
    let duplicate = tools()
    duplicate.object_id = app.object_id
    require(plan_inventory(host, 0, [app, duplicate]).is_error(), "two packages claiming one object")

    # Both headless packages are valid alone. Their shared module name
    # would make a lookup ambiguous even though neither has a card.
    let nested = tools()
    nested.object_id = "child"
    nested.package_id = "example.tools.child"
    nested.declaration = replace(tool.declaration, tool.package_id, nested.package_id)
    let outer = tools()
    outer.declaration = replace_first(nested.declaration, nested.package_id, tool.package_id)
    require(plan_inventory(host, 0, [nested]).is_ok() and plan_inventory(host, 0, [outer]).is_ok(),
        "headless packages rejected")
    require(plan_inventory(host, 0, [outer, nested]).is_error(), "overlapping headless modules")

    let next = plan_inventory(host, 0, [app, tool]).unwrap()
    require(next.revision == 1 and next.digest.len() == 64 and next.entries.len() == 2, "approval preview")
    require(activate_inventory(host, 0, initial.digest, [app, tool]).is_error(), "wrong digest")
    require(activate_inventory(host, 0, next.digest, [tool, app]).is_error(), "changed order")
    let other = studio(1)
    other.artifact_sha256 = studio(2).artifact_sha256
    require(activate_inventory(host, 0, next.digest, [other, tool]).is_error(), "changed build")
    other.artifact_sha256 = app.artifact_sha256
    other.object_version = 2
    require(activate_inventory(host, 0, next.digest, [other, tool]).is_error(), "changed object version")
    require(inspect_inventory(host).unwrap().revision == 0, "publication before approval")
    quiet(host)
    require(activate_inventory(host, 0, next.digest, [app, tool]).unwrap() == 1, "install")
    require(activate_inventory(host, 0, next.digest, [app, tool]).is_error(), "replayed approval")
    let saved = inspect_inventory(host).unwrap()
    require(saved.digest == next.digest and saved.entries[0].declaration_sha256 ==
        digest("code/examples/studio.nildata") and saved.entries[1].package_id == tool.package_id, "stored metadata")
    let row = saved.entries[0]
    row.package_id = "other.app"
    app.declaration = ""
    require(inspect_inventory(host).unwrap().entries[0].package_id == "example.studio", "mutable snapshot")
    let palette = inventory_palette(host, target())
    require(palette_commands(palette, "").len() == 5, "headless command leaked")
    let alias = host
    require(close_inventory(alias).unwrap(), "close alias")
    require(inspect_inventory(host).is_error() and palette_commands(palette, "").len() == 0, "close left aliases")
end fn

fn check_restore(host: host_inventory, app: inventory_edition, tool: inventory_edition)
    let saved = inspect_inventory(host).unwrap()
    require(saved.revision == 1 and saved.entries.len() == 2, "recovered inventory")
    quiet(host)
    require(inventory_package(host, app).is_error(), "unverified restart")
    require(not restore_inventory(host, [app]).unwrap_or(false), "partial restore")
    require(not restore_inventory(host, [tool, app]).unwrap_or(false), "out-of-order restore")
    require(restore_inventory(host, [app, tool]).unwrap(), "restore")
    let palette = inventory_palette(host, target())
    let pkg = inventory_package(host, app).unwrap()
    require(inventory_package(host, tool).unwrap().package_id == tool.package_id, "headless dispatch")
    let plan = resolve_placement(palette, layout, pkg, target()).unwrap()
    require(plan.modules.len() == 2 and plan.modules[0] == "example.studio.editor", "restored layout")

    let old = inventory_palette(host, target())
    let changed = studio(1)
    changed.declaration = app.declaration + "\n"
    require(not restore_inventory(host, [changed, tool]).unwrap_or(false), "changed declaration")
    require(resolve_placement(old, layout, pkg, target()).is_error(), "failed restore retained a menu")
    quiet(host)
    require(restore_inventory(host, [app, tool]).unwrap(), "restore after mismatch")
    let alias = inventory_palette(host, target())
    changed.declaration = app.declaration
    changed.artifact_sha256 = studio(2).artifact_sha256
    require(inventory_package(host, changed).is_error(), "freshly measured bytes differ")
    require(palette_commands(alias, "").len() == 0, "stale menu after failed lookup")
    quiet(host)
    require(inspect_inventory(host).unwrap().digest == saved.digest, "restore wrote inventory")
end fn

fn operator_subject() -> admission_subject
    return admission_subject { principal_id: "writer", session_id: "login-1", actor: actor_person,
        context_id: "desk", instance_id: "export-1", target_id: "draft-1", target_generation: 1 }
end fn

fn issue_export(session: inventory_session, edition: inventory_edition) -> admission_request
    let rule = admission_rule { package_id: "example.studio", package_version: "1.0.0",
        module_id: "example.studio.export", verb_id: "export-text", capabilities: ["note.read", "text.export"],
        gives: "text/plain", consequence: consequence_outward }
    return issue_inventory_admission(session, edition, rule, new_object().unwrap(), 10, 20)
end fn

fn consume_export(session: inventory_session, edition: inventory_edition, request: admission_request) -> admission_receipt
    return consume_inventory_admission(session, edition, request, "draft-generation", operator_subject(),
        "example.studio.export", "export-text", new_object().unwrap(), 11, true)
end fn

fn replace_build(host: host_inventory, app: inventory_edition, tool: inventory_edition)
    require(restore_inventory(host, [app, tool]).unwrap(), "restore before replacement")
    let old = inventory_package(host, app).unwrap()
    let palette = inventory_palette(host, target())
    let next = studio(2)
    let session = start_inventory_session(host, app, operator_subject(), "draft-generation", "approval-1")
    let pending = issue_export(session, app)
    require(pending.verdict.allowed, "issue before update")
    let completed = start_inventory_session(host, app, operator_subject(), "draft-generation", "approval-2")
    let receipt = consume_export(completed, app, issue_export(completed, app))
    require(receipt.allowed and check_inventory_receipt(completed, app, receipt), "receipt before update")
    let reused = studio(1)
    reused.artifact_sha256 = next.artifact_sha256
    require(plan_inventory(host, 1, [reused, tool]).is_error(), "changed image under same object version")
    reused.artifact_sha256 = app.artifact_sha256
    reused.declaration = app.declaration + "\n"
    require(plan_inventory(host, 1, [reused, tool]).is_error(), "changed declaration under same object version")
    let update = plan_inventory(host, 1, [next, tool]).unwrap()
    require(plan_inventory(host, 0, [next, tool]).is_error(), "stale plan revision")
    require(activate_inventory(host, 1, inspect_inventory(host).unwrap().digest, [next, tool]).is_error(),
        "old digest authorized a new build")
    require(palette_commands(palette, "").len() == 5, "declined update changed the live menu")
    require(check_inventory_receipt(completed, app, receipt), "declined proposal revoked session")
    require(activate_inventory(host, 1, update.digest, [next, tool]).unwrap() == 2, "replace")
    require(plan_inventory(host, 2, [app, tool]).is_error(), "object version rollback")
    let refused = consume_export(session, next, pending)
    require(not refused.allowed and refused.tag == "" and refused.sequence == 0, "pending approval survived replacement")
    require(not issue_export(session, next).verdict.allowed, "new approval in a retired session")
    require(not check_inventory_receipt(completed, next, receipt), "old receipt verified on replacement")
    let current = start_inventory_session(host, next, operator_subject(), "draft-generation", "approval-3")
    require(consume_export(current, next, issue_export(current, next)).allowed, "new session after replacement")
    require(revoke_inventory_session(current) and not revoke_inventory_session(current), "explicit revocation")
    let fresh = inventory_package(host, next).unwrap()
    require(fresh.generation != old.generation, "reused installation generation")
    require(resolve_placement(palette, layout, old, target()).is_error(), "old menu accepted replacement")
    require(inventory_package(host, app).is_error(), "outdated installation still available")
    quiet(host)
end fn

fn withdraw(host: host_inventory, app: inventory_edition, tool: inventory_edition)
    let saved = inspect_inventory(host).unwrap()
    require(saved.revision == 2 and saved.entries[0].object_version == 2 and
        saved.entries[0].artifact_sha256 == app.artifact_sha256, "replacement did not persist")
    require(restore_inventory(host, [app, tool]).unwrap(), "restore replacement")
    let palette = inventory_palette(host, target())
    let empty = plan_inventory(host, 2, []).unwrap()
    require(activate_inventory(host, 2, empty.digest, []).unwrap() == 3, "withdraw")
    require(palette_commands(palette, "").len() == 0 and inventory_package(host, tool).is_error(), "stale tools")
    quiet(host)
end fn

fn main() -> i32
    if arg_count() != 2 then return 2 end if
    let action = arg(0)
    let dir = arg(1)
    let opened = open_inventory(dir, scope, action == "create")
    let host = opened.host
    if action == "reject" then
        require(opened.status != "ok" and inspect_inventory(host).is_error(), "unexpected open")
        quiet(host)
        return 0
    end if
    require(opened.status == "ok", "open " + action + " failed " + opened.status)
    if action == "create" then
        require(open_inventory(dir, scope, false).status != "ok", "shared exclusive lock")
        check_initial(host, studio(1), tools())
        require(open_inventory(dir, scope, true).status != "ok", "clobbered inventory")
        require(open_inventory(dir, "other.desk", false).status != "ok", "wrong scope")
        return 0
    else if action == "restore" then check_restore(host, studio(1), tools())
    else if action == "replace" then replace_build(host, studio(1), tools())
    else if action == "withdraw" then withdraw(host, studio(2), tools())
    else if action == "empty" then
        let state = inspect_inventory(host).unwrap()
        require(state.revision == 3 and state.entries.len() == 0, "withdrawal did not persist")
        quiet(host)
    else if action == "changed" then
        require(restore_inventory(host, [studio(1), tools()]).unwrap(), "restore before storage change")
        let palette = inventory_palette(host, target())
        let app = studio(1)
        let pending = start_inventory_session(host, app, operator_subject(), "draft-generation", "storage-1")
        let request = issue_export(pending, app)
        let past = start_inventory_session(host, app, operator_subject(), "draft-generation", "storage-2")
        let receipt = consume_export(past, app, issue_export(past, app))
        require(request.verdict.allowed and receipt.allowed and check_inventory_receipt(past, app, receipt),
            "missing approval before storage change")
        require(write_text(dir + "/inventory.bin", "unexpected").unwrap(), "fixture change")
        # Consumption must notice the changed storage without a separate inspection.
        let denied = consume_export(pending, app, request)
        require(not denied.allowed and denied.tag == "" and denied.sequence == 0, "stale approval after storage loss")
        require(not check_inventory_receipt(past, app, receipt), "receipt survived storage loss")
        require(inspect_inventory(host).is_error() and palette_commands(palette, "").len() == 0, "stale bytes")
        require(inventory_package(host, studio(1)).is_error(), "stale lookup")
    else
        return 2
    end if
    require(close_inventory(host).unwrap(), "release inventory lock")
    println(action + " passed")
    return 0
end fn
