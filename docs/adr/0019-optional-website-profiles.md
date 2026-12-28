<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0019 · Mount persistent website storage through an optional HTML extension

Accepted for the hosted Linux preview on 2026-12-28.

## Context

Photon needs its selected website profile to survive a browser restart.
Existing embedded applications use a temporary WebView. Importing a new
intrinsic into the base source would prevent older compilers from even
checking those applications. A silent retry with a different storage
policy would give the caller an incorrect account of what it mounted.

## Decision

Keep the base HTML source and its imports unchanged. Only an explicit
request for [anomalous.html.profile](../../code/anomalous.html.profile/readme.md)
adds the `nilwebview.profile` book. The CLI and manifest reader recognize
this exact nested name. The release catalog stays unchanged. Build and
stage include the checked base module once and preserve both source paths.

Configure the host-selected provider and forward the UI parent and the
absolute directory to `mount_profile_view`. Return the same pending
`html_control` record as a temporary mount. Propagate failure to the caller.
The provider owns storage validation, locking and WebKit configuration.
The caller owns the trusted directory tree and profile lifetime. Existing
polling, load exclusion, host navigation policy and close behavior apply.

## Tradeoffs

A profile-enabled host must match the SDK, external book and GTK provider.
It must protect persistent data from other accounts and avoid reusing a
profile across unrelated callers. An ordinary HTML host need not change
its SDK. Keeping the original module independently buildable duplicates
the short initial control literal. The browser checks cover those initial
fields and subsequent transitions. No guest storage privilege is implied.

## Verification

Run `make kit` and `make html-contract` with an older mount-capable SDK.
A missing book or unsupported intrinsic must fail profile staging without
publishing the destination. Inspect the opt-in reach without web sources.
With the matching profile tools, run `make html-profile-consumer` and
`make html-profile` on a private display. Exercise refusal, mounting, the
Ready event, overlapping loads, repeated close, persistence across process
restarts and separation between two directories on one loopback origin.
