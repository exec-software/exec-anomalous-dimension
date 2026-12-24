<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# exec-anomalous-dimension

**The Anomalous application development kit.** Everything a developer outside
this organization needs to build applications on Anomalous: the public,
developer-facing interfaces to the kernel and to the backend systems that run
on it.

Comparable to the Windows SDK rather than to Linux headers — not only the
declarations, but the tools, the records, and the explanation of what each
interface is for.

## What a dimension is

A **dimension** is a collection of APIs and code that a program enters to gain
capability. It is what other systems call a library, a framework or an SDK,
static or dynamic, and it replaces all three words here.

The word was chosen for the verbs, because the verbs are what those three
words never had:

```text
open a dimension      bind to it, reflect over it, load it at run time
close a dimension     release it, and everything reached through it
```

You open a dimension and what it describes becomes sayable. You close it and
it stops being sayable. A library is a book you read from; a dimension is a
space you enter, and leave. That difference is not decoration: a dimension is
reflective by construction, so what a program may say after opening one is
discoverable at run time rather than fixed when it was compiled.

It also follows from how Anomalous thinks about data. Data here is a **shape**
rather than a pile of individual units, and the question worth asking of a
thing is not what fields it has but what it gives you and where else it can be
used. A dimension is the same idea applied to capability: not a list of
symbols to link against, but a region of what can be said.

## What is in here

Each dimension is a directory under `code/`, named for what it opens onto.
Every one carries its own manifest, its interfaces in Ny, Matrix or both, the
records that say why it is shaped as it is, and whatever interop a foreign
language needs to reach it.

The kit is built **alongside** the system rather than after it. A kernel
capability is not finished when the kernel can perform it; it is finished when
somebody outside this organization can reach it, which means it lands here in
the same breath. See the standing rule in `exec-anomalous/AGENTS.md`.

## Status

Pre-alpha, like everything else in the Anomalous tree, and honest about it:
what is here is what the kernel can actually do and has proofs for, not a
roadmap written as though it were already true. Where an interface is
specified but not yet reachable, it says so in its own manifest.

## Layout

```text
code/                 the dimensions
.execute/             the Execute project runtime: toolchain, pages, runtime
seed.md               how to reconstruct the picture after a context cutoff
```

Clone with `--recurse-submodules` and run `setup.sh` once.
