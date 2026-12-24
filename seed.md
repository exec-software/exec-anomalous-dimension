<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Seed — exec-anomalous-dimension (2026-12-23)

Read this first after a context cutoff, then `readme.md`, then
`exec-anomalous/seed.md`, `exec-anomalous/docs/nomenclature.md` and
`exec-anomalous/docs/adr/0177` (the record that created this repository).

## What this repository is

The **Anomalous application development kit**: the public, developer-facing
interfaces to the kernel and the backend systems, so that people outside this
organization can build applications on the whole OS. Windows SDK in ambition
rather than Linux headers — tools and records as well as declarations.

Created 2026-12-23 from `exec-anomalous-canon-template`, at the owner's
instruction, early on purpose: the kit is meant to be built *alongside* the
system, not reconstructed from it afterwards.

## Dimension — the term

A **dimension** is a collection of APIs and code a program enters to gain
capability: library, framework and SDK, static and dynamic, all one word here.

Chosen for the verbs, which those words never had. You **open** a dimension —
bind it, reflect over it, load it at run time — and what it describes becomes
sayable. You **close** it and it stops being sayable. A library is a book you
read from; a dimension is a space you enter and leave, and being reflective is
part of what it is rather than a feature bolted on.

It also follows the shape architecture: data on Anomalous is a shape rather
than a pile of units, and the question worth asking is what a thing gives you
and where else it can be used. A dimension is that applied to capability — a
region of what can be said, not a list of symbols to link.

### The collision with `grimoire`, and how it is settled

ADR 0172 defined **grimoire** as "library (static or dynamic): linked code
other artifacts bind against, carrying no execution authority of its own",
which is exactly what `dimension` now names. The owner's instruction was to
rename static and dynamic libraries as dimensions, so **dimension supersedes
grimoire as the term**, and ADR 0177 records that.

What is *not* done, and is the first thing to pick up: `grimoire` is also a
**repository category** in the ADR 0172 naming scheme
(`exec-anomalous-<category>-<name>`, cloned to `<category>/<name>/`), with two
live private repos under it — `exec-anomalous-grimoire-effigy` and
`exec-anomalous-grimoire-matrix` — and a submodule path in the main tree.
Renaming the term is a decision; renaming the category moves repositories and
breaks submodule paths, which is mechanical work with a blast radius and was
deliberately not bundled into the same change. Until it happens, the term is
`dimension` and the category is still `grimoire`.

Note this repository is itself named against the scheme: `exec-anomalous-
dimension`, with no category, because the owner named it directly and because
the kit is not one library among others — it is the public face of all of
them.

## What is here

```text
code/anomalous.rite/     the first dimension: what a program may ask the kernel to do
.execute/                the Execute project runtime, from the canon template
```

### `anomalous.rite`

Opens onto the kernel. Eleven operations, each requiring its own right.
`dimension.nildata` splits them honestly into `reach.proven` (the eight the
running kernel performs with proofs) and `reach.specified` (the three link
rites, implemented in the kernel and **not yet dispatched to from any shipped
vessel**). That split is the most important convention in this repository: an
interface that is declared and unreachable reads exactly like a working one,
which has now happened seven times in this tree, so the kit states reach
rather than leaving a developer to discover it.

`open.ny` compiles today — verified with `runtime/nilcompiler`, module
`anomalous::rite`.

**It carries no ABI numbers, on purpose.** Operation numbers, right bits and
payload kinds live in `anomalous-abi` and are ours and unstable: the link
operations took 9, 10 and 11 this month and the payload-kind range widened
from `0..=10` to `0..=15` in the same change. The dimension supplies the
ability to reach the kernel, not bindings to its layout — the position the
shipped Ny vessel already takes, and the reason a dimension is opened rather
than linked.

## What is not done

- **Matrix side.** `open.ny` exists; the Matrix equivalent does not. The
  manifest claims both languages, so this is the manifest running ahead of the
  tree — fix it or narrow the claim.
- **C interop.** Claimed in the manifest, absent in the tree. Same note.
- **Everything above the kernel.** The backend systems — vessels, session,
  document protocol, the desktop surfaces — have no dimension yet. The rite
  dimension is the one everything else is reached through, so it was first.
- **`close`.** The verb is in the vocabulary and nothing implements it. Worth
  being blunt about: a dimension that cannot be closed is a library with a
  better name, and the reflective half of the idea is unbuilt.
- **Tools.** A Windows-SDK-style kit has tools, and this one has none yet.
- **`setup.sh`** comes from the template unmodified and has not been run here.
