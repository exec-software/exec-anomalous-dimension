# Dimension roadmap

## Package qualification

The first source candidate is `v1-rc.1`.

- Reproduce the [Djinn package](djinn.md) in two clean checkouts at the same revision and compare SHA-256 digests.
- Verify that the archive contains the Ny workbench, application kit and examples, preserving the existing SDK archive selection.
- Run the workbench checks with the pinned NIL tools and verify the original package inventory separately.

Advance the package version only after recording the results in the release review.

## Production cross-porting

The freestanding x86-64 profile can build and run selected applications.
A production release needs repeatable evidence in all five areas below.
C23 and C++23 select language modes. The [mixed-language check](adr/0057-mixed-language-features.md)
verifies specific features with the chosen Clang. Library coverage is narrower.

| Area | Working evidence | Next acceptance test |
| --- | --- | --- |
| Executable and memory | `cc-expanded` runs a 16-bit histogram alongside compact and large programs. [`cc-compact-headers`](adr/0089-compact-headers.md) reduces the Ny request code on all three layouts. The [expanded map](adr/0056-expanded-console.md) allows 128 KiB of code, 640 KiB of state, a 256 KiB arena and a 64 KiB stack. `cc-data-guest` checks writable initializers and pointers. [`cc-hag-usage`](adr/0064-hag-memory.md) measures arena occupancy and a lower bound on stack writes, then checks task reuse after exhausting the arena. [`cc-stack-usage`](adr/0075-stack-usage.md) observes stack writes across constructors, main and teardown on the expanded layout, plus known writes on compact and large. [`cc-arena`](adr/0079-arena-search.md) checks exhaustion, reuse and moving resizes alongside live Ny storage on all three layouts. [`cc-arena-usage`](adr/0084-arena-usage.md) measures the reservation after exit handlers across all three layouts and alongside stack writes in A2E. | Establish stack headroom under representative worst-case inputs. |
| C runtime | [`cc-startup`](adr/0060-console-startup.md) compares a two-file application with Linux using writable arguments and an explicit environment. `cc-input`, `cc-exit-guest` and `cc-assert` cover streams, termination and diagnostics. [`cc-setjmp`](adr/0069-nonlocal-jumps.md) checks nonlocal returns across C and C++ frames. [`cc-time`](adr/0062-utc-calendar.md) checks UTC calendars and fixed launch timestamps. [`cc-fp`](adr/0065-x87-sse2.md) exercises x87 and SSE2 state, conversions, [scalar math](adr/0066-scalar-math.md), [decimal output](adr/0067-floating-format.md), [numeric input](adr/0068-floating-input.md) and the original HAG allocator regression. [`cc-statistics`](integrations.md#summarize-measurements) compares a complete C++ filter with Linux across two boots. [`cc-descriptors`](adr/0090-file-descriptors.md) verifies shared descriptor and stream access. [`cc-writable`](adr/0080-writable-streams.md) and `cc-stdout-file` exercise temporary files and preserve one binary result across boots. [`cc-result`](adr/0086-console-result.md) saves 64 KiB while retaining all 15 console writes. | Verify live wall, monotonic and CPU clocks and transcendental functions against Linux. Qualify larger files and live filesystem operations beyond a single saved result. |
| C++ runtime | [`cc-string`](adr/0061-gnu-strings.md) checks owning strings, vectors and storage reuse. `cc-bindings` runs the original NIL binding classifier against Linux. `cc-data-guest` checks constant initialization. [`cc-lifetimes`](adr/0063-cxx-lifetimes.md) compares dynamic initialization and static destruction across an archive and C callbacks. [`cc-rtti`](adr/0072-cxx-rtti.md) checks type identity and dynamic casts through an archive, including virtual and repeated bases. [`cc-exceptions`](adr/0073-cxx-exceptions.md) checks a throw across a C bridge, destructor order, rethrow and nested allocation failure. [`cc-checked`](adr/0074-checked-errors.md) recovers from GNU container errors across an archive. [`cc-checked-usage`](adr/0075-stack-usage.md) measures the inventory example through repeated throws. [`cc-nil-contracts`](adr/0081-console-streams.md) compares two complete upstream NIL test programs and measures stack writes with GNU C++ console output. [`cc-heap-usage`](adr/0091-heap-usage.md) separates live and peak C/C++ payload from arena reservations across reallocations and C++ teardown. | Exercise larger upstream workloads and check steady-state memory use over repeated requests. |
| Threads and synchronization | `cc-gnu` and the GNU variant of `cc-data-guest` check lock-free integer operations in one task. TLS sections are rejected. | Start and join two threads. Verify isolated TLS, a contended mutex, wakeups and teardown while preserving register state. |
| Application qualification | The HAG registry, allocator and word counter compare guest behavior with hosted results. [`cc-zpipe`](adr/0088-zpipe.md) links the Nibz zlib sources into a C filter and compares compressed and decompressed files with Linux across boots. [The A2E pattern adapter](adr/0083-a2e-pattern.md) runs unchanged on all 39 upstream search cases, including the compile and backtracking limits. `verify-package` tests a reproducible offline kit. | Qualify a multi-command application with its original build system and file workflow using the packaged SDK. |

### Repeat the port checks

Set `NIL_SDK`, `ANOMALOUS_ROOT` and `HAG_ROOT` as described in the
[integration guide](integrations.md#compile-an-existing-c-application).
With GNU 13 or 14 C++ headers, CMake, Ninja, GNU patch and QEMU installed,
run `make cc-ports`. This runs all three memory layouts, startup arguments,
read-only snapshots, named output, binary stdout, temporary files, UTC timestamps, mixed-language state and atomic operations,
assertion failures, nonlocal jumps, HAG comparisons and the word counter memory test. It also tests GNU owning
strings and, with a driver that advertises `--static-lifetimes`, C++ static
initialization and teardown. Set
`NIL_COMPILER_ROOT` to the [NIL compiler checkout](integrations.md#build-the-nil-binding-classifier)
to include the binding classifier.
With the [ELF3 loader](integrations.md#save-a-binary-result), set
`ANOMALOUS_TEST_RESULT=1` for 64 KiB results. Set `ANOMALOUS_TEST_ZPIPE=1`
and supply the [compression sources](integrations.md#compress-and-recover-a-file)
to add the full zpipe round trip.
With the [floating-point loader](integrations.md#use-floating-point-arithmetic),
set `ANOMALOUS_TEST_FP=1` to include the x87 and SSE2 tests.
With a driver that advertises `--rtti`, set `ANOMALOUS_TEST_RTTI=1` for the
[C++ runtime type checks](integrations.md#identify-c-objects-at-runtime).
With a driver that advertises `--exceptions` and the expanded floating-point
loader, set `ANOMALOUS_TEST_EXCEPTIONS=1` for [exception handling](integrations.md#catch-c-exceptions).
The console stream test runs with `cc-ports`. When exception tests are
enabled, set `NIL_FRAMEWORK_ROOT` to include the [NIL compiler contract suites](integrations.md#run-the-nil-compiler-contract-tests).
The exception checks include `cc-deque`. Set `ANOMALOUS_TEST_A2E_PATTERN=1`
with both [A2E source roots](integrations.md#run-the-a2e-pattern-adapter)
to include the binary adapter. For `verify-package`, also set
`ANOMALOUS_TEST_GXX=1` to exercise those guest links.
Set `ANOMALOUS_TEST_PYTHON=1` to include the
[CPython table check](integrations.md#check-the-cpython-built-in-table).
Set `ANOMALOUS_TEST_PYTHON_NUMERIC=1` for the [numeric C ABI comparison](integrations.md#check-the-cpython-numeric-calling-convention)
with the floating-point loader and CPython 3.12 development library.
Run `make verify-package` separately to check the source distribution.

### Python follows C and C++

The [built-in table](adr/0048-cpython-table.md) and [object header](adr/0049-cpython-objects.md)
tests exercise C declarations and inline operations from CPython 3.12.
The [numeric probe](adr/0070-cpython-numeric-abi.md) passes real float and
complex objects to a target-compiled C function on Linux. The same
object file processes raw records on Anomalous.
The next gate is a target-generated `pyconfig.h` and the complete
`Python.h` include tree, including wide characters and platform types.
Replace the test deallocator with real object and type lifetimes, then
exercise interpreter startup, an import, script output, exception reporting
and shutdown on repeated launches. Measure the memory and runtime services
needed against the five areas above.

## Guest page surface

**Candidate for Photon.** An independent Ny guest needs a scrollable
panel for a locally rendered page. This is a proposed host contract.
There is no public page surface or trusted activation event in `v1-rc.1`.

### What can be reused

The [native vessel fixture](../code/anomalous.rite/readme.md) can fill
one solid rectangle of at most 1,338 pixels and read inserted session
text. Neither operation identifies a focused control. Physical input,
display updates and semantic surfaces are still listed as specified.
The [hosted desk](../code/anomalous.desk/readme.md) can inspect shape
metadata and look up shortcuts. It cannot authenticate an input event.
The [hosted Atom contract](../code/anomalous.presentation/readme.md)
can check hit regions, order focusable controls and resolve a control
against a supplied mount generation and revision. The presenter still
needs to bind those values to live input and a visible frame.

Uniscreen already [draws clipped rows](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0245-render-lambda-in-bounded-rows.md)
and [tracks enabled controls during paint](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0249-explore-the-painted-unibar.md).
These are private presenter features. The guest text renderer at that
revision covers printable ASCII. The [Linux WebView](../code/anomalous.html/readme.md)
remains a separate hosted control.

### Smallest useful contract

1. The host supplies a panel identity unique to this mount, viewport
   width and height, scale, scroll offset and a layout revision. Use the
   same coordinate transform for painting, clipping and hit testing.
   A scroll, resize or scale change invalidates the previous hit regions
   and pending activations until the new revision is presented.
2. Accept one bounded frame of checked solid rectangles, literal UTF-8
   runs with x, baseline, font size, bold and colour, and enabled controls
   with local IDs and bounds. Validate the complete frame before replacing
   the displayed revision and its hit regions together. Reject malformed
   text, overflowing geometry or excess work without a partial update.
3. The host owns keyboard focus, scrolling and input provenance. Activate
   on release over the same visible, enabled control that received the
   press, or by keyboard on the focused control. Deliver one activation
   for the mounted panel, presented revision and control ID. Consume it
   once. A page message or caller-supplied coordinates cannot mint it.
   Check any resulting privileged action separately.

### Evidence needed before exposing the API

Exercise a Ny guest with a local page, multibyte text, an overlapping
button and a scrolled viewport at two scales. Verify the displayed
pixels and the activated control agree. A rejected frame must preserve
the last good frame and hit map. Test pointer cancellation, focus loss,
disabled controls, replay and a queued activation after scrolling,
resizing, relayout or remounting. None may activate a stale target.
Page rendering and local controls must be testable entirely offline.
