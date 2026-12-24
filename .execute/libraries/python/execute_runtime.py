# Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
"""Execute runtime shim for Python.

A client of the runtime, not a second source of truth: it reads `.execute/`
and appends to the Enigama log, and never creates a directory or initialises
the store. See ../readme.md for the contract these shims share.
"""

from __future__ import annotations

import os
from typing import Dict, Optional

AREAS = ("runtime", "toolchain", "library", "files",
         "void", "temp", "pages", "code")

CONFIG_RELATIVE = os.path.join(".execute", "project.nildata")
LOG_RELATIVE = os.path.join(".execute", "void", "enigama", "enigama.log")


class Problem(Exception):
    """Raised when the runtime is absent, or a config leaves the subset.

    Its text is the shared wording every shim prints, so the three agree on
    failure as well as on success.
    """


def find_root(start: str = ".") -> Optional[str]:
    """Walk up from `start` for the directory holding .execute/project.nildata.

    Returns None rather than falling back to the current directory: guessing a
    root would make a shim write into the wrong project.
    """
    current = os.path.abspath(start)
    while True:
        if os.path.isfile(os.path.join(current, CONFIG_RELATIVE)):
            return current
        parent = os.path.dirname(current)
        if parent == current:          # reached the filesystem root
            return None
        current = parent


def load(root: str) -> Dict[str, str]:
    """Read .execute/project.nildata, parsing only the documented subset.

    A line outside the subset raises instead of being skipped: a partial parse
    cannot be told apart from a complete one by the caller.
    """
    path = os.path.join(root, CONFIG_RELATIVE)
    try:
        with open(path, "r", encoding="utf-8") as handle:
            raw = handle.read()
    except OSError as problem:
        raise Problem(f"cannot read {path}: {problem}") from problem

    fields: Dict[str, str] = {}
    seen_object = False
    for number, line in enumerate(raw.splitlines(), start=1):
        text = line.strip()
        if not text or text.startswith("#"):
            continue
        if text.startswith("nildata "):
            continue
        if text == "object":
            seen_object = True
            continue
        if text == "end object":
            seen_object = False
            continue
        if not seen_object:
            raise Problem(f"content outside an object: {text}")
        key, separator, value = text.partition(" is ")
        value = value.strip()
        if not separator or not (value.startswith('"') and value.endswith('"') and len(value) >= 2):
            raise Problem(f"outside the supported subset: {text}")
        fields[key.strip()] = value[1:-1]
    return fields


def area(root: str, name: str) -> str:
    """Resolve a runtime area to an absolute path."""
    if name not in AREAS:
        raise Problem(f"unknown area {name}; known: {', '.join(AREAS)}")
    if name == "code":                 # code/ sits beside the runtime
        return os.path.join(root, "code")
    return os.path.join(root, ".execute", name)


def log(root: str, message: str) -> None:
    """Append one line to the Enigama log.

    Fails when Enigama is not initialised rather than creating the store: that
    is `execute enigama init`'s job, and a shim inventing it would produce a
    log the runtime does not know about.
    """
    path = os.path.join(root, LOG_RELATIVE)
    if not os.path.isfile(path):
        raise Problem(
            f"Enigama is not initialised ({path} is absent); "
            "run 'execute enigama init'"
        )
    with open(path, "a", encoding="utf-8") as handle:
        handle.write(message + "\n")


def report(root: str) -> str:
    """The shared conformance report. Every shim prints exactly this."""
    fields = load(root)
    lines = [
        "execute runtime shim: python",
        f"  name:        {fields.get('name', '(unset)')}",
        f"  projectType: {fields.get('projectType', '(unset)')}",
        f"  sdk:         {fields.get('sdk', '(unset)')}",
        f"  enigama:     {fields.get('enigama', '(unset)')}",
    ]
    for name in AREAS:
        present = "present" if os.path.isdir(area(root, name)) else "absent"
        lines.append(f"  area {name:<9} {present}")
    return "\n".join(lines)


if __name__ == "__main__":
    import sys

    start = sys.argv[1] if len(sys.argv) > 1 else "."
    found = find_root(start)
    if found is None:
        sys.stderr.write(f"execute: no .execute/project.nildata at or above {start}\n")
        raise SystemExit(1)
    # Report the problem the way the other shims do, rather than letting a
    # traceback out: the shims must agree on failure as well as on success.
    try:
        print(report(found))
    except Problem as problem:
        sys.stderr.write(f"execute: {problem}\n")
        raise SystemExit(1)
