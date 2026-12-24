<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Versioning — the rolling scheme

Each unit of a project is versioned on its own. That independence is the point:
it is what lets one part move while the rest holds still, and it is what the
rolling, dynamic nature of Anomalous requires.

## A unit's version is one rolling number

```text
vN              a qualified release           v1, v5, v66
vN-rc.M         a candidate for that release  v67-rc.1
```

`N` is a single whole number that only ever goes up, and it advances **per
qualified release** — not per commit, not per merge. There is no major, minor
or patch: a unit either rolls forward to a new qualified state or it does not.
Semantic versions are not used.

This is the scheme Antimatter (`v66`), Beholdd (`v5`) and the `execute` tool
(`v1`) already follow. It is a decision of 2026-12-23, and being platform-level
naming it needs a record under
[`decisions.md`](decisions.md) before it is more than this page.

## What a parent pins

A parent pins an **exact** `vN` for each unit, never a range. Rolling means a
unit is free to move on its own; it does not mean a parent silently inherits
the movement. Adopting a unit's new version is a deliberate commit in the
parent that moves the gitlink, and it is reviewable precisely because it is
exact.

## What holds regardless

- **A tag is a claim about a qualified artifact**, not a convenience. Stable
  tags and distribution publication go through the project's release
  qualification; an ordinary source contribution changes no version and
  publishes nothing.
- **A version is per unit.** A parent does not renumber its units, and a unit
  does not inherit the parent's number.
- **The recorded version must match the artifact.** The source identity a
  package claims has to be the commit being qualified. A `VERSION` file that
  disagrees with the tag is a defect, not a detail.
- **Never move a published tag.** Supersede it.

## Migrating the units still on semantic versions

Some repositories were tagged before this was settled and do not yet follow it:

| Repository | Carries | Becomes |
| --- | --- | --- |
| `exec-nil-framework` | `v1.0.0`, `v1.0.0-rc.1` | `v1`, and `v2-rc.1` onward |
| `exec-anomalous-grimoire-effigy` | `v0.1.0` | `v1` at its first qualified release |
| `exec-anomalous-grimoire-matrix` | `v0.1.0` | `v1` at its first qualified release |
| `exec-anomalous-linux-a2eruntime` | `v0.1.0` | `v1` at its first qualified release |

Published tags are not moved or deleted. A unit on `v0.1.0` has not had a
qualified release yet, so its first `vN` is `v1`; the old tag stays as history.
Nothing here is retroactive — it describes what the next tag is, not what the
old ones should have been.
