<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# library — installed libraries

Built libraries a project links or binds against, installed here by the
bootstrap from source under `runtime/`. Install output, not source: deleting
this directory costs a rebuild and nothing else.

Distinct from two neighbours it is easily confused with:

| Directory | Holds | Written by |
| --- | --- | --- |
| `toolchain/` | built **tools** that run | the bootstrap |
| `library/` | built **libraries** that are bound against | the bootstrap |
| `libraries/` | **shim source** for C, Rust and Python | people |

`library/` and `libraries/` differing by one letter while meaning different
things is a hazard this layout carries deliberately, because both names were
specified. In Anomalous vocabulary a library is a **grimoire**
([ADR 0172](https://github.com/exec-software/exec-anomalous/blob/main/docs/adr/0172-adopt-the-gigarepo-layout-and-the-grimoire-term.md)),
so `grimoire/` would be both unambiguous and canonical; changing it is a
decision for the layout, not for this file.

Empty in a fresh clone. The bootstrap populates it; nothing here is committed.
