# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.program_inventory

import nil.std.core
import nil.std.io
import nil.std.system
import anomalous.application
import anomalous.desk
import anomalous.reactor
import anomalous.inventory

fn require(ok: bool, reason: text)
    if not ok then panic(reason) end if
end fn

fn main() -> i32
    if arg_count() != 4 then return 2 end if
    # This host maps one independently inspected fixture to one declaration.
    # Neither the unsigned envelope nor the declaration binds a publisher.
    let edition = inventory_edition { package_id: "example.console", package_version: "1",
        store_id: "test", object_id: "greeting", object_version: 1,
        artifact_sha256: arg(2), declaration: read_text("code/tests/program_inventory.nildata").unwrap() }
    let app = open_application(edition.declaration).unwrap()
    let plan = plan_invocation(app, "example.console.greeting", "greet", "fixture", "first").unwrap()
    require(plan.requires.len() == 1 and plan.requires[0] == arg(3), "OS service and verb disagree")

    let create = arg(0) == "activate"
    let opened = open_inventory(arg(1), "test.program", create)
    require(opened.status == "ok", opened.status)
    let host = opened.host
    if create then
        let proposed = plan_inventory(host, 0, [edition]).unwrap()
        # Inspection of the image alone cannot approve an inventory change.
        require(activate_inventory(host, 0, edition.artifact_sha256, [edition]).is_error(), "unapproved activation")
        require(inspect_inventory(host).unwrap().revision == 0, "refusal changed the revision")
        require(activate_inventory(host, 0, proposed.digest, [edition]).unwrap() == 1, "activate")
    else
        require(arg(0) == "restore", "unknown operation")
        require(inventory_package(host, edition).is_error(), "restart restored authority")
        require(restore_inventory(host, [edition]).unwrap(), "restore after reinspection")
    end if
    let snapshot = inspect_inventory(host).unwrap()
    require(snapshot.revision == 1 and snapshot.entries.len() == 1 and
        snapshot.entries[0].artifact_sha256 == edition.artifact_sha256, "wrong inventory identity")
    let current = inventory_package(host, edition).unwrap()
    require(current.package_id == edition.package_id and current.declaration == edition.declaration, "headless lookup")
    let tab = desk_tab { id: "fixture", title: "Fixture", application: "", package_id: "",
        view_id: "", action_id: "", action_title: "", personal: true }
    let desk = inspect_desk(add_desk(empty_strip(), tab).unwrap(), 0, 0, [], [], []).unwrap()
    let target = reactor_target { desk: desk, cell_id: "root", free_cards: 4, free_profiles: 1, unavailable: [] }
    let menu = inventory_palette(host, target)
    require(palette_commands(menu, "").len() == 0, "headless package offered placement")
    close_palette(menu)
    close_inventory(host).unwrap()
    println(arg(0) + " checked one headless package and zero placement commands")
    return 0
end fn
