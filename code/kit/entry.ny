# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
module anomalous.cc_entry

# The vessel installs the region before __ny_entry starts the NIL context.
# Keep context setup, teardown and failure handling on the normal Ny path.
@interop("host")
fn anomalous_main() -> i32
end fn

fn main() -> i32
    return anomalous_main()
end fn
