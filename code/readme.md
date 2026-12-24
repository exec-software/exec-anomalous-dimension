<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# code

The project's own source. Everything the project is made of lives here;
`.execute/` beside it is the runtime that builds and runs it, and nothing in
`.execute/` is this project's source.

Layout inside is the project's to choose, and `execute project init` scaffolds
it from the project type:

- `nil-module` — a NIL, Ny or Matrix module or tool.
- `matrix-app` — a Matrix application.
- `existing` — an existing-language project, which gets the shims under
  `.execute/libraries/` for C, Rust or Python.

Built output never belongs here. Builds go to `.execute/toolchain/` when they
are installed tools, and to an ignored `build/` directory otherwise.
