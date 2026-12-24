module anomalous.rite

# Opening the rite dimension.
#
# What a program writes to reach the kernel. Every one of these is declared
# @interop("host") and supplied by the Anomalous side at load time -- none of
# them is implemented here, and that is deliberate rather than unfinished.
#
# ## Why there are no ABI numbers in this file
#
# A program never names an operation number, a right bit or a payload kind.
# Those exist, they are in `anomalous-abi`, and they are **ours and unstable**:
# the three link operations took numbers 9, 10 and 11 this month, and the
# payload-kind range widened from 0..=10 to 0..=15 in the same change. A kit
# that published those numbers would be publishing a promise it has no
# intention of keeping.
#
# So what the dimension supplies is the *ability to reach* the kernel, not
# bindings to its layout. A program says `console_write("hello")` and the host
# knows what that costs; if the numbering changes underneath, the program does
# not. This is the same position the shipped Ny vessel takes, and it is the
# whole reason a dimension is opened rather than linked.
#
# ## Rights are not requested here either
#
# Each of these requires a right, and a program does not ask for one -- it is
# granted rights when it is admitted, by somebody who decided what it may do.
# Calling without the right is refused by the kernel, which is the correct
# place for that refusal and not something a declaration can soften.

# --- The eight proven rites ------------------------------------------------

# Write bounded text to the visible console. Returns what was committed, which
# is not always what was offered: a program that cares should read it back.
@interop("host")
fn console_write(message: text) -> i64
end fn

# Consume one bounded physical-input event, as text.
@interop("host")
fn input_read() -> text
end fn

# Terminate this task with an explicit status.
@interop("host")
fn task_exit(status: i64)
end fn

# Yield the processor without transferring ownership or authority.
#
# Nothing about what ran while you were away is observable from here, by
# design. Everything the program holds is exactly as it left it.
@interop("host")
fn task_yield()
end fn

# Submit a bounded display update to an authorized surface.
@interop("host")
fn display_update(surface: i64, bytes: text) -> i64
end fn

# Consume one semantic action from one authorized private session route.
@interop("host")
fn session_input_read() -> text
end fn

# Submit one fixed copied semantic-surface snapshot to an authorized endpoint.
@interop("host")
fn semantic_surface_submit(endpoint: i64, snapshot: text) -> i64
end fn

# Poll one fixed copied semantic-surface snapshot from an authorized endpoint.
@interop("host")
fn semantic_surface_read(endpoint: i64) -> text
end fn

# --- The three link rites --------------------------------------------------
#
# Declared and performed by the kernel; not yet dispatched to from any shipped
# vessel. A program written against these compiles and will refuse at run time
# until the host side lands. Stated in `dimension.nildata` under
# `reach.specified` so this is a known gap rather than a surprise.

# Declare an export port, and what everything leaving through it carries.
#
# `emits` is the classification every value sent through this port will be
# labelled with. It is checked against an exposure somebody else wrote: a
# program may declare only within what it has been permitted to offer, so an
# over-broad `emits` is refused rather than quietly narrowed.
#
# The circle this belongs to is never passed. The kernel takes it from the
# caller, because a program naming its own circle is a program that can claim
# to be another one.
@interop("host")
fn port_declare(endpoint: i64, emits: i64) -> i64
end fn

# Send one bounded value through a bond.
#
# The classification that crosses is the **port's**, not the sender's claim
# about it. A value carries what the port it left through said it carries, and
# there is nowhere in the payload for a program to write its own label.
@interop("host")
fn endpoint_send(port: i64, endpoint: i64, value: text) -> i64
end fn

# Receive one bounded value, having stated what it is wanted for.
#
# `purpose` is answered against rules a person set. A refusal leaves the
# message in the queue rather than consuming it, so a receiver that asks for
# the wrong purpose has not destroyed what it could not read.
@interop("host")
fn endpoint_receive(endpoint: i64, purpose: i64) -> text
end fn
