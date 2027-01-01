<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0095 · Keep card settings with the live card

Accepted for the hosted preview on 2027-01-01.

## Problem

Opening another instance to show preferences loses the relationship to the
current card. Moving these preferences to a global screen can also silently
change who owns a stored value. A normal request for a running system app
should focus it. An intentional second launch needs a separate host decision.

## Decision

Keep the existing application schema and add one optional card-only
[settings declaration](../../code/examples/card-settings.nildata). Its
title is searchable. Its route is inline, overlay or Uniscreen. Its action
must name a no-argument verb on that same card. Reuse the invocation planner
so the route retains every capability and port requirement. The host still
approves the verb and checks the current surface before dispatch. Older
strict readers will refuse packages that opt in to this field.

A settings navigation never creates a module instance. When a host binds a
stored property, use the original binding to resolve the route. Recheck the
session, caller, generation, declaration, time and scoped slot. Return only
public metadata. Do not consume a grant or read, write or migrate a value.
Keep the store, package, module, context and label unchanged, including
while an external Uniscreen view is in front. Recheck on every operation.
The instance identifies the live target and is deliberately absent from
the storage key, as in [ADR 0006](0006-application-properties.md).

Keep launch planning independent. Explicitly nonrepeatable cards use an
existing instance when available. An alternate start requires a distinct
ID and a separate host decision. The host serializes lookup, reservation
and launch for its chosen scope. A proposed plan cannot reserve an ID or
authenticate a gesture.

## Tradeoffs

This avoids another settings store or an implicit settings privilege.
It does require hosts to maintain their own instance registry, enforce
visibility and hold on to the same binding when presentation changes.
Multiple simultaneous cards in one context share settings for that module.
There is no automatic UI, guest service or renderer in this change.

## Verification

Run `make applications properties kit` with a hosted NIL SDK. On a
matched Linux LLVM SDK set `DIMENSION_PROPERTIES_NATIVE=1` to compare the
staged Ny host with a native build. The [host fixture](../../code/tests/card_settings.ny)
covers three routes, missing and invalid declarations, action requirements,
focus, alternate launches, version preservation, changes of caller and
source, expiry, revocation and a closed store. The [Matrix consumer](../../code/examples/card-settings.matrix)
and Reactor CLI inspect the public plan independently.

Run `LAMBDA_ROOT=/path/to/exec-lambda make lambda reactor` to check
catalogue and palette discovery. A settings title adds search terms to
the owning card. The placement command cannot open or authorize its verb.
On a matched LLVM SDK set `DIMENSION_LAMBDA_NATIVE=1` to exercise native
projection as well. The property tests also check a missing live port,
read-only access and preservation of a pending one-use approval.
