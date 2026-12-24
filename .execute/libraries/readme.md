<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# libraries — runtime shims for other languages

Almost everything is NIL framework. Some projects are not, and those still need
to reach the Execute runtime: to find it, read the project's identity, resolve
the runtime areas, and write to the Enigama log. These shims are that access,
one per language, all implementing the same contract.

A shim is a client of the runtime, never a second source of truth. The runtime
owns `.execute/`; a shim only reads it and appends to the log.

## The contract

Every shim offers the same five things. Names follow each language's
conventions; behaviour does not vary.

| Operation | Meaning |
| --- | --- |
| `find_root(start)` | Walk up from `start` for the directory holding `.execute/project.nildata`. Empty result when there is none. |
| `load(root)` | Read that file and return the project's fields. |
| `area(root, name)` | Resolve a runtime area: `runtime`, `toolchain`, `void`, `temp`, `pages`, `code`. |
| `log(root, message)` | Append one line to `.execute/void/enigama/enigama.log`. Fails if Enigama is not initialised. |
| `name` / `project_type` / `sdk` / `enigama` | The fields from the project config. |

A shim never creates a directory and never initialises Enigama. `setup.sh`
makes the areas; `execute enigama init` creates the store. A shim that cannot
find the root reports it rather than guessing at the current directory.

## The nildata subset

`nildata` is the preferred data-transfer format, and these shims deliberately
read **only the subset `.execute/project.nildata` uses**:

```text
nildata 1
object
  name is "demo"
  projectType is "nil-module"
end object
```

That is: a version line, one `object`, and flat `key is "value"` fields with
text values. Nested objects, arrays, numbers and booleans are **not** parsed. A
shim meeting something outside the subset reports the unsupported line instead
of guessing — a partial parse of a config is worse than a refusal, because the
caller cannot tell which fields are real.

Widening the subset is a deliberate change to all shims together, so they never
disagree about what a config means.

## Building and consuming

These commands are the ones actually used to verify the shims, not a sketch.

**C** — the header is the whole contract; compile the translation unit into
whatever the project already builds:

```sh
cc -std=c99 -Wall -Wextra -Wpedantic -Werror -c -o execute_runtime.o \
   .execute/libraries/c/execute_runtime.c
```

It needs `_XOPEN_SOURCE 700`, which the source sets itself. On this glibc
`_POSIX_C_SOURCE 200809L` does **not** expose `realpath`; that was measured,
not assumed. Build the self-test binary with `-DEXECUTE_RUNTIME_MAIN`.

**Rust** — build it as a library crate, which is how it is meant to be
consumed:

```sh
rustc --edition 2021 --crate-type lib -D warnings \
      .execute/libraries/rust/execute_runtime.rs
rustc --edition 2021 -D warnings --extern execute_runtime=libexecute_runtime.rlib your.rs
```

Pulling it in as a `mod` of a binary instead makes every `pub` item that the
binary does not call into dead code, so `-D warnings` fails on variants the
caller never constructs. Use a crate, or accept the warnings deliberately.

**Python** — import it, or run it directly for the report:

```sh
python3 .execute/libraries/python/execute_runtime.py <project-root>
```

## Testing them

The shims must agree. `tests/conformance.sh` runs all three against one project
and compares their output byte for byte:

```sh
.execute/libraries/tests/conformance.sh <project-root>
```

A shim that cannot be built on the machine is reported as skipped, never as
passing.

## Areas

`area(root, name)` resolves these, and only these:

| Area | Path | Note |
| --- | --- | --- |
| `runtime` | `.execute/runtime` | fetched source |
| `toolchain` | `.execute/toolchain` | built tools |
| `library` | `.execute/library` | built libraries |
| `files` | `.execute/files` | the project's documents |
| `void` | `.execute/void` | reusable scratch, periodically purged |
| `temp` | `.execute/temp` | transient |
| `pages` | `.execute/pages` | company standards |
| `code` | `code/` | the project's own source, **beside** the runtime |

A name outside this set is refused, not guessed. Adding one is a change to all
three shims at once, which is what `tests/conformance.sh` is for.
