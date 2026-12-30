#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C TZ=UTC0
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/calendar check.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-std=c23 -Wall -Wextra -Werror -pedantic-errors)
for name in calendar strftime integer; do
    ./dimension cc "${strict[@]}" -Dtm=guest_tm -Os -ffunction-sections -fdata-sections \
        -c "code/kit/freestanding/$name.c" -o "$stage/$name.o"
done
# Prefix the guest definitions, including its errno cell, while leaving
# memcpy, strlen and strchr available from the Linux test executable.
ld -r "$stage"/{calendar,strftime,integer}.o -o "$stage/time.o"
nm -gP --defined-only "$stage/time.o" | awk '$2 == "T" { print $1, "guest_" $1 }' > "$stage/names"
objcopy --redefine-syms="$stage/names" "$stage/time.o" "$stage/guest.o"
./dimension cc --host "${strict[@]}" -O2 -no-pie code/tests/time/calendar.c "$stage/guest.o" -o "$stage/check"
"$stage/check"
