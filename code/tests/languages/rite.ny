# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.rite
import anomalous.rite

fn main() -> i64
    # Oversized extents must be rejected before control crosses into the host.
    if anomalous.rite::display_fill(0, 0, 9223372036854775807, 1, 0) != -1 then
        return 2
    end if
    if anomalous.rite::display_fill(0, 0, 1, 1339, 0) != -1 then
        return 3
    end if
    let written = anomalous.rite::console_write("probe")
    let heard = anomalous.rite::session_input_read()
    let count = anomalous.rite::task_yield()
    let drawn = anomalous.rite::display_fill(0, 0, 1, 1, 0)
    let port = anomalous.rite::port_declare(1, 1)
    if port < 0 then return 4 end if
    let sent = anomalous.rite::endpoint_send(0, "hello")
    if sent != 1 then return 5 end if
    anomalous.rite::endpoint_receive(0, 7)
    return written + count + drawn + anomalous.rite::console_write(heard)
end fn
