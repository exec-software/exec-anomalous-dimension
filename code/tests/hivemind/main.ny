# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.hivemind
import anomalous.warrant
import review

# Ny owns the verdicts and the counter. The graph only sees a count and a
# boolean. These local examples cannot grant authority or request a retry.
fn main() -> i32
    let allowed = Verdict { allowed: true, because: "Present.", remedy: "", grantable: true }
    let blocked = Verdict { allowed: false, because: "Policy.", remedy: "", grantable: false }
    let missing = Verdict { allowed: false, because: "Absent.", remedy: "Ask.", grantable: true }

    let mut total: i64 = 0
    total = review::tally(total, is_grantable(allowed))
    total = review::tally(total, is_grantable(blocked))
    if total != 0 then panic("counted a grant or a policy refusal") end if
    total = review::tally(total, is_grantable(missing))
    if total != 1 then panic("missed a grantable refusal") end if
    if review::tally(4294967296, true) != 4294967297 then panic("truncated i64") end if
    println("Hivemind counted one grantable refusal")
    return 0
end fn
