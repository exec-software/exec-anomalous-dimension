<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Reporting security issues

Use the repository's private vulnerability reporting when available. If no
private channel exists, open a minimal issue asking for one, without exploit
details, credentials, or private data. Ordinary bugs can be reported publicly.

Include the affected revision, the component involved, your platform, and a
minimal reproduction. Do not test against another person's machine or
infrastructure.

## Permission checks

The [warrant module](code/anomalous.warrant/readme.md) helps an application
interpret a decision. The host checks authority for each operation. A local
prediction alone grants no access. Report any case in which a caller can
use that prediction to bypass a host decision.

- A manifest is descriptive. A program can author a different manifest
  or modify its local view. Host authorization must be independent of
  these values. A metadata change that confers rights is a security issue.
- Application plans carry the caller's requested capabilities and context.
  Only a trusted host may resolve those claims. A port match or a visible
  Reactor entry supplies no permission to run a verb or read data.
- Hosted approvals live in trusted process memory. A caller with direct
  access to the issuer or its class fields could supply its own policy.
  Keep both private. Bind each operation to a live authenticated principal,
  session, package edition, target generation and host rule. Serialize
  cancellation, checking and dispatch. Treat replay, acceptance after
  expiry or targeting a replacement guest through the documented host
  path as security issues. The tests simulate identity and approval input.
- The local settings model assumes a single trusted host. Its fields are
  accessible to same-process code. Keep secrets and untrusted modules out
  of this model. Closing a session invalidates that local binding only.
  The optional Linux snapshot requires an owner-only directory with
  trusted ancestors and cooperating writers. Its checksum detects damage.
  Anyone who can replace both the content and checksum can change values.
  Never use preferences to authenticate a caller, grant rights or load code.
- A closed C handle must stop dispatch through that handle and every
  copy. Keep the scope alive, at its original address, and serialize calls
  as documented. Calling a host symbol directly is outside the adapter's
  lifetime contract. The host must enforce its own rights.
- The standalone VM refuses native host calls. This is expected. Report
  a refusal that still performs the requested effect.
- Run the build tools and setup script only from a trusted checkout with
  a trusted SDK. The command reads source files and executes compiler and
  interpreter binaries. It does not sandbox applications.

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
