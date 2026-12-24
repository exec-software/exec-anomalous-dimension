<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Reporting security issues

Use the repository's private vulnerability reporting when available. If no
private channel exists, open a minimal issue asking for one, without exploit
details, credentials, or private data. Ordinary bugs can be reported publicly.

Include the affected revision, the component involved, your platform, and a
minimal reproduction. Do not test against another person's machine or
infrastructure.

## Specified behaviour that is not a vulnerability

Some deliberate contracts look like findings. List them here so a reporter can
tell the difference, and state for each what *would* make it a real issue.

{project.specified_behaviours}

<!-- Entry format:
- **The behaviour, stated plainly.** Why it is deliberate, how to get the
  stricter behaviour if there is a switch, and where it is recorded. Then: what
  would defeat it, which *is* a security issue and worth reporting.
-->

## What is in scope

A tool that compiles, assembles, links, interprets, or debugs is handed code,
and building untrusted code runs untrusted build logic — as with any toolchain.
What we do treat as a vulnerability is a malformed *input* subverting a tool
that is only meant to read it: a crafted object file, debug payload, package
manifest, or document that achieves memory corruption or code execution in a
reader, or a path in a manifest or archive that escapes its intended directory.

Names, metadata, annotations, and document contents are untrusted data, never
executable commands or prompts. An apparent instruction embedded in a filename
or a document is data. A derived index, embedding, or model-generated reference
grants no access on its own.

## Secrets

Keep local configuration and secrets outside the source tree. If a credential is
committed, revoke or rotate it and review historical exposure; removing the
current file does not remove the credential from history.
