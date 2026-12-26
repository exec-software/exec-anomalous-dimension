# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.warrant
import anomalous.warrant

fn check(condition: bool, label: text)
    if not condition then panic("failed: " + label) end if
end fn

fn main() -> i64
    check(link_count == 5, "five links")
    check(link_name(link_expose) == "expose", "expose")
    check(link_name(link_emit) == "emit", "emit")
    check(link_name(link_connect) == "connect", "connect")
    check(link_name(link_use) == "use", "use")
    check(link_name(link_act) == "act", "act")
    check(link_name(-1) == "unknown", "negative link")
    check(link_name(link_count) == "unknown", "unknown link")

    check(consequence_count == 6, "six consequences")
    check(consequence_name(consequence_arrangement) == "arrangement", "arrangement")
    check(consequence_name(consequence_preference) == "preference", "preference")
    check(consequence_name(consequence_execute) == "execute", "execute")
    check(consequence_name(consequence_outward) == "outward", "outward")
    check(consequence_name(consequence_destructive) == "destructive", "destructive")
    check(consequence_name(consequence_interrupt) == "interrupt", "interrupt")
    check(consequence_name(-1) == "unknown", "negative consequence")
    check(consequence_name(consequence_count) == "unknown", "unknown consequence")
    check(unattended_may(consequence_arrangement), "arrange unattended")
    check(unattended_may(consequence_preference), "set a preference unattended")
    check(not unattended_may(consequence_execute), "execute requires review")
    check(not unattended_may(consequence_outward), "outward requires review")
    check(not unattended_may(consequence_destructive), "destruction requires review")
    check(not unattended_may(consequence_interrupt), "interruption requires review")
    check(not unattended_may(-1), "negative consequence denied")
    check(not unattended_may(consequence_count), "unknown consequence denied")

    let granted = Verdict { allowed: true, because: "Present.", remedy: "", grantable: true }
    let refused = Verdict { allowed: false, because: "Blocked.", remedy: "", grantable: false }
    let missing = Verdict { allowed: false, because: "Absent.", remedy: "Ask.", grantable: true }
    check(is_allowed(granted), "grant")
    check(not is_grantable(granted), "never request an existing grant")
    check(not is_allowed(refused), "refused")
    check(not is_grantable(refused), "permanent refusal")
    check(not is_allowed(missing), "missing grant")
    check(is_grantable(missing), "grantable refusal")
    println("Ny warrant checks passed")
    return 0
end fn
