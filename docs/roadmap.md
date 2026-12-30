# Dimension package qualification

The first source candidate is `v1-rc.1`.

- Reproduce the [Djinn package](djinn.md) in two clean checkouts at the same revision and compare SHA-256 digests.
- Verify that the archive contains the Ny workbench, application kit and examples, preserving the existing SDK archive selection.
- Run the workbench checks with the pinned NIL tools and verify the original package inventory separately.

Advance the package version only after recording the results in the release review.

## Production cross-porting

The freestanding x86-64 profile can build and run selected applications.
A production release needs repeatable evidence in all five areas below.
C23 and C++23 select language modes. Library coverage is narrower.

| Area | Working evidence | Next acceptance test |
| --- | --- | --- |
| Executable and memory | `cc-large` and `cc-data-guest` check compact and large launches, writable initializers, pointers and fresh state. The larger profile has 32 KiB of code and constants, 8 KiB of state, a 16 KiB arena and a 4 KiB stack. | Measure a larger existing application. Increase stack, image and heap limits together with admission checks and repeat the overflow and cleanup tests. |
| C runtime | `cc-input`, `cc-exit-guest` and `cc-assert` cover one read-only snapshot, streams, termination and diagnostics. Only the writable program name is supplied as an argument. | Run an application with multiple arguments, environment values and independent files. Verify clock behavior, floating-point arithmetic and math against Linux. |
| C++ runtime | `cc-gnu-projects`, `cc-vector` and `cc-data-guest` cover selected GNU containers, integer parsing, ownership and constant initialization. | Port an owning-string workload. Exercise constructor order, static destruction, RTTI and exception unwinding across translation units. |
| Threads and synchronization | `cc-gnu` and the GNU variant of `cc-data-guest` check lock-free integer operations in one task. TLS sections are rejected. | Start and join two threads. Verify isolated TLS, a contended mutex, wakeups and teardown while preserving register state. |
| Application qualification | The HAG registry, allocator and word counter compare guest behavior with hosted results. `verify-package` tests a reproducible offline kit. | Build a complete project from a clean checkout using the packaged SDK. Run its upstream suite on Linux and Anomalous, document any port changes and compare output, status and resource use. |

### Repeat the port checks

Set `NIL_SDK`, `ANOMALOUS_ROOT` and `HAG_ROOT` as described in the
[integration guide](integrations.md#compile-an-existing-c-application).
With GNU 13 or 14 C++ headers, CMake, Ninja, GNU patch and QEMU installed,
run `make cc-ports`. This runs both memory layouts, mixed-language state
and atomic operations, assertion failures and the three HAG comparisons.
Set `ANOMALOUS_TEST_PYTHON=1` to include the
[optional CPython check](integrations.md#check-the-cpython-built-in-table).
Run `make verify-package` separately to check the source distribution.

### Python follows C and C++

The [built-in table](adr/0048-cpython-table.md) and [object header](adr/0049-cpython-objects.md)
tests exercise C declarations and inline operations from CPython 3.12.
The next gate is a target-generated `pyconfig.h` and the complete
`Python.h` include tree, including wide characters and platform types.
Replace the test deallocator with real object and type lifetimes, then
exercise interpreter startup, an import, script output, exception reporting
and shutdown on repeated launches. Measure the memory and runtime services
needed against the five areas above.
