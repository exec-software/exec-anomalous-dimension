# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Regenerate review.hvb with PYTHONPATH="$HIVE_SDK/hive.zip" python3 author.py."""

from pathlib import Path

from hive import choose, fn, module, unit


@fn(public=True)
def tally(total: "i64", grantable: "bool") -> "i64":
    return choose(grantable, lambda: total + 1, lambda: total)


if __name__ == "__main__":
    Path(__file__).with_name("review.hvb").write_bytes(unit(module("review"), tally))
