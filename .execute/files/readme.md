<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# files — the project's documents

Documents and files the project carries: what a person or an agent reads,
rather than what the build produces.

Anomalous stores every file at the root and addresses it by tags and by what it
is, not by extension or by its place in a tree
([filesystem direction](https://github.com/exec-software/exec-anomalous/blob/main/specs/system/filesystem.md)).
This directory is the staging ground for that on a host which still has
directories: a file here is expected to carry its own identity, so that moving
to a tag-addressed store is a change of address and not a change of meaning.

Distinct from `pages/`, which holds the **company standards** every project
carries. A standard is the same in every repository; a file here belongs to
this project alone.

Committed, unlike the other runtime areas.
