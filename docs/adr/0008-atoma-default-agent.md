<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0008 · Keep Atoma identity separate from platform authority

Recorded 2026-12-27. Default selection is an OS decision. Authenticated
native operations remain specified.

## Context

Anomalous presents the same semantic operations to people and agents.
Applications need a stable default agent identity and a way to show when
that agent is available. Atoma can also take part in conversations on
another device or on an Atoma Host. Those sessions carry their own
identity and authority.

## Decision

Use Atoma as the default. The independently versioned
`exec-anomalous-vessels-atoma` package at `vessels/atoma` supplies its
identity and readiness for the native guest. Readiness reports
availability. It does not grant permission to discover protected data
or perform a rite.

The platform broker uses the same versioned declaration and policy for
human and agent requests. It ties a preview to the requested action and
target, resolves the current principal, attendance and grants, and
rechecks them before dispatch. Record the principal, policy decision and
outcome under one trace. Revocation and cancellation are platform
operations. Model output, phone pairing and access to Atoma Host cannot
mint native warrants.

This keeps the application's presentation usable whether or not an agent
is connected. It also means remote conversation continuity and local
action dispatch require separate authentication. Reuse the existing
admission and warrant vocabulary while the native broker and transport
are developed. See the [integration guide](../integrations.md#atoma).

## Verification and limits

Check that the Anomalous package resolves to the Atoma default and that
an isolated guest can show it when the agent is offline. An independent
proof for authenticated execution must show the same operation preview
and authorization rules for a human and an agent, including denial when
attendance or grants change. It must also exercise cancellation,
revocation and audit attribution through the native broker.

The Dimension admission tests prove existing hosted policy calls. They
do not upgrade the reach of a native Atoma operation. No public module
or manifest entry is added until it can be verified from a consumer. See
[ADR 0001](0001-verify-dimension-reach.md).
