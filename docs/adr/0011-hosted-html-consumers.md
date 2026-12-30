<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0011 · Stage the optional HTML control for Linux applications

Accepted for the Linux source preview on 2026-12-27.

## Context

Photon needs to import the application contract and an HTML control in
the same build. Its toolbar and page can both be loading when a tab closes.
The kit shipped the control as source, but external projects had to arrange
their own import tree. The pinned vessel toolchain has no WebKit provider.
The existing offline test checked certificate refusal only.

## Decision

Allow `show`, `json` and `reach` to inspect `anomalous.html` by name.
For `build` and `stage`, require explicit selection and a compatible hosted
SDK with both web source trees. Run the same checked declaration comparison
used for other hosted modules before publishing the output. Stage the
Dimension source, manifest and license. The consumer supplies the provider
and adds the two external include paths to its own build. Leave `list`,
`check` and the freestanding profile on their existing catalog.

Keep one operation slot per control and poll each view separately. The
host decides whether to navigate as described in [ADR 0010](0010-explicit-web-navigation.md).
A page message carries no native authority. Matching operations to their
views does not establish separate browser profiles or isolate site data.

## Tradeoffs

A working application needs compatible web sources and a provider even
after staging. The source archive stays usable on machines without GTK.
The project test requests loose NIL when the driver offers `--no-bundle`
and runs the corresponding `.native` executable. Earlier drivers already
emit loose NIL and give the native executable the project name. Both paths
exercise the strict interpreter directly.
A separate HTTPS test requires bubblewrap and a host with a compatible
CA bundle path. It mounts a one-use test root over the bundle inside a
private client namespace. This exercises normal certificate validation
without installing a certificate on the host. It does not establish
public site compatibility or support for WebKit inside an Anomalous guest.

## Verification

Run `make kit` on the pinned SDK. Missing web inputs and an HTML vessel
build must fail without publishing an output. With the [host prerequisites](../../code/anomalous.html/readme.md#build-and-verify),
run `make html-consumer` to build independent Ny and Matrix projects.
Run `xvfb-run -a dbus-run-session -- make html-https` to include the
provider checks. The strict VM and native client must route messages to
the correct view, finish a toolbar load after the page closes, fetch the
trusted page once and refuse the other certificate before any document
request. The host CA bundle must match its original bytes.
