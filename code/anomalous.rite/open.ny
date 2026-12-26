module anomalous.rite

# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

# Ny and Matrix share these public functions. The private host symbols are
# supplied by the native Ny vessel. It owns the mailbox and all ABI layout.
# Importing this module grants no rights. The host and kernel still check them.

@interop("host")
fn anomalous_rite_console_write(message: text) -> i64
end fn

@interop("host")
fn anomalous_rite_input_read() -> text
end fn

@interop("host")
fn anomalous_rite_yield() -> i64
end fn

@interop("host")
fn anomalous_rite_display_fill(x: i64, y: i64, width: i64, height: i64, colour: i64) -> i64
end fn

@interop("host")
fn anomalous_rite_port_declare(endpoint_slot: i64, tags: i64) -> i64
end fn

@interop("host")
fn anomalous_rite_endpoint_send(bond_slot: i64, value: text) -> i64
end fn

@interop("host")
fn anomalous_rite_endpoint_receive(endpoint_slot: i64, purpose: i64) -> text
end fn

# Offer one nonempty, NUL-free message of at most 4056 bytes. The native
# vessel traps on invalid length. On success it returns the committed count.
pub fn console_write(message: text) -> i64
    return anomalous_rite_console_write(message)
end fn

# Wait for text on the authorized session route. The native host reuses
# the storage on the next read. Consume or copy the text before then.
pub fn session_input_read() -> text
    return anomalous_rite_input_read()
end fn

# Resume with the number of times this vessel has yielded.
pub fn task_yield() -> i64
    return anomalous_rite_yield()
end fn

# Fill a rectangle with 0x00RRGGBB on the vessel's display surface.
# Returns the number of pixel bytes submitted or -1 for a malformed patch.
pub fn display_fill(x: i64, y: i64, width: i64, height: i64, colour: i64) -> i64
    # Bound each extent before the host multiplies them. A patch has
    # room for at most 1338 RGB pixels even if its other extent is one.
    if width > 1338 then
        return -1
    end if
    if height > 1338 then
        return -1
    end if
    return anomalous_rite_display_fill(x, y, width, height, colour)
end fn

# Declare the vessel's current export port within the exposure the host
# has already admitted. A denial invalidates the previous port and returns
# -1. Slot zero is a valid success.
pub fn port_declare(endpoint_slot: i64, tags: i64) -> i64
    return anomalous_rite_port_declare(endpoint_slot, tags)
end fn

# Send 1..32 printable ASCII bytes through the current port. Its declaration
# supplies the label. Returns 1 on success and 0 on refusal or invalid text.
pub fn endpoint_send(bond_slot: i64, message: text) -> i64
    return anomalous_rite_endpoint_send(bond_slot, message)
end fn

# State a purpose in the unsigned 32-bit range. A denial returns empty
# text and leaves the value queued. Consume or copy a nonempty delivery
# before the next receive reuses its storage. Invalid purposes trap.
pub fn endpoint_receive(endpoint_slot: i64, purpose: i64) -> text
    return anomalous_rite_endpoint_receive(endpoint_slot, purpose)
end fn
