<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Repositories

A project is not a program. It is a package of functionality with a shipped
workflow, and it is assembled from independently versioned units rather than
kept as one tree.

## Naming

```text
exec-<product>-<category>-<name>
```

Grouping by area is the point: the root, child, child scheme carries context
and makes a unit findable without a directory listing. For Anomalous the
categories so far are

| Category | What it holds |
| --- | --- |
| `vessels` | supervised OS services |
| `applications` | support applications |
| `grimoire` | libraries: linked code carrying no execution authority |

**`grimoire` is the category; `dimension` is the term.** As of 2026-12-23 a
library, static or dynamic, is a *dimension* -- a region of capability a
program opens and closes, rather than a book it reads from. The category name
and the two repositories under it have not been renamed, because that moves
repositories and breaks submodule paths; see ADR 0177 in `exec-anomalous`.
| `canon` | authoritative declared forms — standards and templates |

A new category is a platform-level naming decision and needs a record. So does
a new term for the vocabulary that names it.

## Assembly

The root repository is cloned, and its one script builds the rest around it.
Each unit is a submodule at `<category>/<name>/`, so clone with
`--recurse-submodules`.

Never edit a submodule from the parent. Commit inside the unit first, then move
the gitlink in the parent. A parent commit that moves a gitlink to an unpushed
unit commit is broken for everyone else.

## Links across units

A file inside a unit links back to the parent with an absolute URL, so the link
resolves both embedded and standalone. Parent-side links into a unit stay
relative. Check them: a relative-link checker catches the whole class.

## Visibility

A unit starts **private** and opens when it has been audited and is a release
candidate. Where the parent is public, outside clones see an incomplete tree
until then, and that is accepted deliberately rather than worked around.

## Every unit stands alone

A unit is distributed on its own, so it carries its own `license`,
`contributors.md`, `notice.md`, and the `.execute/` runtime. A standard that
exists only in the parent does not travel with it. That is the whole reason the
corp standards live inside each repository instead of in one central place a
clone leaves behind.
