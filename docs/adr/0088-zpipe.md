<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0088 · Qualify streaming zlib compression across two boots

Accepted on 2027-01-01. Uses the [large binary result](0086-console-result.md)
and the [arena report](0084-arena-usage.md).

## Problem

A generated file probe exercises the byte limit but gives little evidence
about existing C filters. A real compression pipeline allocates working
memory, processes multiple input and output buffers, and may discover a
damaged stream after writing almost all of its output.

## Decision

Build Mark Adler's public-domain zpipe 1.4 unchanged. Take the eight
required zlib 1.3.2 implementation files and eleven headers from Nibz
revision `88b13703cde0c6ec8789b9a5533dd33d2a2934d0`. Verify all twenty
files against the [manifest](../../code/tests/zpipe/SHA256SUMS) in a
private directory. Build a target static archive and an independent
Linux reference from the same sources and compiler settings.

Use the documented `MAX_MEM_LEVEL=7` configuration in both builds.
This reduces the deflater's tables enough to fit the 256 KiB arena
while retaining the 32 KiB window. Use the ordinary C entry point,
binary stdin and redirected stdout. Keep diagnostics and the arena
report on the console. Require the full task status from the transcript
as well as the shell exit status.

## Tradeoffs

The smaller hash table can change compressed bytes and throughput.
Compare exact bytes only between matching configurations. Also verify
interoperability with Python's zlib on the host. This test covers the
streaming filter and its library subset. It does not qualify the Nibz
engine, gzip file APIs, a dynamic linker or a Python runtime on Anomalous.

## Verification

Follow the [integration guide](../integrations.md#compress-and-recover-a-file)
and run `make cc-zpipe`. Compress 65,280 bytes, feed the resulting file
to a second boot and compare the restored data with Linux. Decode a
separate stream to exactly 65,536 bytes. A one-byte overflow must report
a write error and a missing final byte must report invalid data. Both
failures must preserve the previous file. Inspect the recorded reservation
for each mode. For a packaged offline link use
`ANOMALOUS_TEST_ZPIPE=1 make verify-package` with the same sources.
