<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Anomalous Dimension

Dimension is the application development kit for
[Anomalous](https://github.com/exec-software/exec-anomalous). It gives Ny
programs names for kernel operations and a way to interpret permission
decisions without hard-coding the operating system’s internal operation numbers.

A **dimension** groups related interfaces, a manifest, and a guide. The
current pre-alpha kit includes two.

| Interface | Use it to | Where it runs |
| --- | --- | --- |
| [`anomalous.rite`](code/anomalous.rite/readme.md) | Request console output, read input, yield a task, or update a display | The Anomalous host supplies the operations and checks the caller’s rights. |
| [`anomalous.warrant`](code/anomalous.warrant/readme.md) | Name an action’s consequences and interpret an approval or refusal | Local Ny helpers can run in the NIL interpreter. The host retains authority. |

## Try a permission check

An unattended agent can rearrange a window, but starting a program requires
approval. An application can check this rule before offering to queue a launch.

With the [NIL SDK](https://github.com/exec-software/exec-nil-framework)
installed, set `NIL_SDK` to the directory containing `nilcompiler` and
`nilinterpreter`. From the repository root, create `build/` with
`mkdir -p build` and save this example as `build/example.ny`.

```ny
module warrant_demo
import anomalous.warrant

fn main() -> i32
    println(link_name(link_connect))
    if not unattended_may(consequence_execute) then
        println("Wait for approval")
    end if
    return 0
end fn
```

Compile the example with the [warrant module](code/anomalous.warrant/open.ny)
and run it locally. No Anomalous guest is required.

```sh
"$NIL_SDK/nilcompiler" --no-bundle -o build/example.nil \
    code/anomalous.warrant/open.ny build/example.ny
"$NIL_SDK/nilinterpreter" --no-ai --strict-bounds build/example.nil
```

```text
connect
Wait for approval
```

The result is a prediction. Only the host can grant permission. If the host
refuses a request, display the verdict’s `because` field and offer its `remedy`
when `is_grantable` returns true.

## Build the interfaces

To compile both Ny modules as NIL libraries, run the following from the
repository root.

```sh
mkdir -p build
for name in rite warrant; do
    "$NIL_SDK/nilcompiler" --emit-library --emit-binary-nil --no-bundle \
        -o "build/$name.nillib" "code/anomalous.$name/open.ny"
done
```

The [rite declarations](code/anomalous.rite/open.ny) depend on host bindings.
The [rite manifest](code/anomalous.rite/dimension.nildata) distinguishes
operations exercised by shipped services from the three calls still awaiting
integration, `port_declare`, `endpoint_send`, and `endpoint_receive`.
The [warrant manifest](code/anomalous.warrant/dimension.nildata) records
the limits of local checks. Matrix bindings and C interoperability are
planned. This release supplies Ny source.

For the optional Execute development tools, run
`./setup.sh --no-clone --project-type nil-module` with `NIL_SDK` set to
a complete SDK. This installs a local copy and builds the Execute CLI under
`.execute/toolchain/`. Run `.execute/toolchain/execute/scripts/execute.sh --help`
to see its commands.

## Project information

[Contributing](contributing.md) · [Security](security.md) · [Contributors](contributors.md) · [MIT License](license) · [Notices](notice.md)
