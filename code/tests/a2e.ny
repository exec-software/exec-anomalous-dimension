# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.a2e
import nil.std.core
import anomalous.warrant
import fission

# Run main on both runtimes to initialize the real warrant constants.
# These are predictions. No provider, disk image or guest is available.
fn main() -> i32
    if next_state("prelaunch", "start").unwrap_or("") != "running" then return 1 end if
    if next_state("running", "pause").unwrap_or("") != "paused" then return 2 end if
    if next_state("paused", "resume").unwrap_or("") != "running" then return 3 end if
    if next_state("running", "resume").is_ok() then return 4 end if
    if next_state("stopped", "status").is_ok() then return 5 end if
    if next_state("running", "monitor").is_ok() then return 6 end if
    if not unattended_may(consequence_arrangement) then return 7 end if
    if unattended_may(consequence_execute) then return 8 end if
    if unattended_may(consequence_interrupt) then return 9 end if
    if unattended_may(consequence_destructive) then return 10 end if
    if unattended_may(999) then return 11 end if
    return 0
end fn
