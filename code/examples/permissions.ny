# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module examples.permissions

import nil.std.core
import anomalous.permissions

fn main() -> i64
    # The trusted host supplies the current session, clock and permitted rows.
    let current = permission_stamp {
        audience_id: "owner", session_id: "desktop-1", generation: 4, revision: 9
    }
    let request = permission_record {
        id: "notes.read", domain: "data", state: "pending", subject: "Studio",
        purpose: "Preview the selected note", resource: "Project notes", scope: "Read once",
        issued: 10, expires: 40
    }
    let snapshot = project_permissions(current, 10, [request])
    if snapshot.status != "ready" then return 1 end if
    let rows = permission_rows(snapshot.view, current, 11).unwrap()
    if rows.len() != 1 then return 2 end if

    # Navigation identifies the host review screen. It grants no access.
    let link = resolve_permission_link(snapshot.view, current, 12, rows[0].id, "review").unwrap()
    if link.id != "notes.read" or link.destination != "review" or
       link.generation != current.generation or link.revision != current.revision then return 3 end if
    if not retire_permissions(snapshot.view) then return 4 end if
    println("Permission review ready.")
    return 0
end fn
