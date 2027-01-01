# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.installed_hardware

import nil.std.core
import nil.std.io
import nil.std.system
import nil.std.text
import anomalous.hardware
import anomalous.admission
import anomalous.inventory
import anomalous.warrant

# A host measures two different artifacts with an unchanged declaration.
fn edition(source: text, version: i64, artifact: text) -> inventory_edition
    return inventory_edition {
        package_id: "org.anomalous.hardware", package_version: "v1-rc.1",
        store_id: "test", object_id: "hardware", object_version: version,
        artifact_sha256: sha256_hex(read_regular_bytes(artifact, 65536).unwrap()).unwrap(),
        declaration: source
    }
end fn

fn install(host: host_inventory, revision: i64, version: inventory_edition)
    let plan = plan_inventory(host, revision, [version]).unwrap()
    if activate_inventory(host, revision, plan.digest, [version]).unwrap() != revision + 1 then
        panic("Inventory revision did not advance")
    end if
end fn

fn main() -> i32
    let opened = open_inventory(arg(0), "test.hardware", true)
    if opened.status != "ok" then panic(opened.status) end if
    let host = opened.host
    let source = read_text(arg(1)).unwrap()
    let first = edition(source, 1, "code/anomalous.hardware/tests/hardware.ny")
    let second = edition(source, 2, "code/anomalous.hardware/tests/hardware.matrix")
    let who = admission_subject {
        principal_id: "operator", session_id: "login-7", actor: actor_person,
        context_id: "settings", instance_id: "viewer", target_id: "report", target_generation: 21
    }
    install(host, 0, first)
    let prior = inventory_package(host, first).unwrap()
    let pending = hardware_read_issue(prior.declaration, who, "display", true, 10, 20)
    if not pending.verdict.allowed then panic("Expected approval before update") end if
    install(host, 1, second)
    let current = inventory_package(host, second).unwrap()
    if prior.declaration != current.declaration then panic("Declaration changed") end if
    # Check the measured edition as well as user permission under the host lock.
    let unchanged = current.generation == prior.generation
    if hardware_read_consume(pending.grant, current.declaration, who, "display", [arg(2)], unchanged, 11, true).is_ok() then
        panic("A new build inherited disclosure")
    end if
    let fresh = hardware_read_issue(current.declaration, who, "display", true, 12, 20)
    let selected = inventory_package(host, second).unwrap()
    let allowed = selected.generation == current.generation
    let report = hardware_read_consume(fresh.grant, selected.declaration, who, "display", [arg(2)], allowed, 13, true)
    if report.unwrap().display.unwrap().width != 1024 then panic("Wrong report") end if
    close_inventory(host).unwrap()
    println("Inventory replacement required fresh hardware approval")
    return 0
end fn
