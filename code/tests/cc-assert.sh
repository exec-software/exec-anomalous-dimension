#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-assert.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc assert.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" -fsyntax-only code/kit/freestanding/assert.c

# Use the same translation unit to check enabled, disabled and re-enabled
# assertions, including the case where NDEBUG is defined to zero.
long_file=$(printf '界%.0s' {1..190})
cat > "$stage/check.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
#ifdef __cplusplus
#define HEADER <cassert>
#else
#define HEADER <assert.h>
#endif
#include HEADER
#if defined(__cplusplus)
struct flag { constexpr explicit operator bool() const { return true; } };
static_assert((assert(flag{}), true));
#if __cplusplus > 202302L
template<class T, class U> constexpr bool same_size = sizeof(T) == sizeof(U);
static_assert((assert(same_size<int, unsigned>), true));
#endif
#elif __STDC_VERSION__ >= 202311L
#if __STDC_VERSION_ASSERT_H__ != 202311L || defined(static_assert)
#error Invalid C23 assert header
#endif
inline void compound(void) {
    assert((int[]){1, 2}[1] == 2);
    assert(((struct local { int code; }){.code = 1}).code);
}
#elif __STDC_VERSION__ >= 201112L
static_assert(sizeof(int) == 4, "int width");
#endif
static void first(int *value) { assert(++*value == 1); }
#define NDEBUG 0
#include HEADER
static void disabled(int *value) {
    (void)value;
    assert(++*value);
    assert(undeclared());
}
#undef NDEBUG
#include HEADER
static void cleanup(void) { puts("cleanup"); }
static void check(int value) {
#line 87 "check"
    assert(value % 2 == 1);
}
static void long_check(void) {
C
printf '#line 91 "%s"\n' "$long_file" >> "$stage/check.c"
cat >> "$stage/check.c" <<'C'
    assert(0);
}
#line 100 "check"
int main(void) {
    int value = 0;
    first(&value);
    disabled(&value);
    assert(++value == 2);
    if (value != 2 || atexit(cleanup)) return 1;
    int input = getchar();
    if (input == 'l') long_check();
    check(input);
    return 0;
}
C
cp "$stage/check.c" "$stage/check.cpp"
for std in c99 c11 c17 c23; do
    ./dimension cc "${strict[@]}" -std="$std" -fsyntax-only "$stage/check.c"
done
if [[ -n ${ANOMALOUS_GXX_INCLUDE:-}${ANOMALOUS_TEST_GXX:-} ]]; then
    ./dimension c++ --libstdc++ "${strict[@]}" -std=c++26 -fsyntax-only "$stage/check.cpp"
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
for std in c++17 c++23 c++26; do
    ./dimension c++ "${strict[@]}" -std="$std" -fsyntax-only "$stage/check.cpp"
done
for lang in cc c++; do
    std=c23
    if [[ $lang == c++ ]]; then std=c++26; fi
    for args in '' '1, 2'; do
        if printf '#include <assert.h>\nvoid check(void) { assert(%s); }\n' "$args" |
            ./dimension "$lang" -std="$std" -fsyntax-only - 2>"$stage/invalid"; then
            echo "$std accepted assert($args)" >&2
            exit 1
        fi
    done
done

# A disabled assertion should leave exactly the same object as no check.
cat > "$stage/empty.c" <<'C'
#ifdef NDEBUG
#include <assert.h>
#endif
int main(void) {
#ifdef NDEBUG
    assert(undeclared());
#endif
    return 0;
}
C
./dimension cc -c "$stage/empty.c" -o "$stage/empty.o"
./dimension cc -DNDEBUG -c "$stage/empty.c" -o "$stage/disabled.o"
cmp "$stage/empty.o" "$stage/disabled.o"
./dimension cc --make "$stage/disabled.o" -o "$stage/disabled.elf"
nm -P "$stage/disabled.elf" > "$stage/symbols"
if grep -E '^(__anomalous_assert_fail|abort|anomalous_standard_error) ' "$stage/symbols"; then
    echo 'Disabled assertions pulled in diagnostic code.' >&2
    exit 1
fi
./dimension cc --make --large "${strict[@]}" "$stage/check.c" -o "$stage/c.elf"
./dimension c++ --make --large "${strict[@]}" -std=c++26 "$stage/check.cpp" -o "$stage/cpp.elf"
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
disk="$stage/assert.img"
digest() { sha256sum < "$1" | cut -c1-64; }
pin=$(./dimension vessel-loader -o "$disk" \
    --sha256 "$(digest "$stage/c.elf")" "$stage/c.elf" \
    --sha256 "$(digest "$stage/cpp.elf")" "$stage/cpp.elf")
unset ANOMALOUS_ROOT NILCC NIL_SDK
printf 0 > "$stage/fail"
printf 1 > "$stage/pass"
printf l > "$stage/long"
result=0
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$disk" \
    --input "$stage/fail" "$stage/c.elf" --input "$stage/fail" "$stage/cpp.elf" \
    --input "$stage/long" "$stage/c.elf" \
    --input "$stage/pass" "$stage/cpp.elf" --input "$stage/pass" "$stage/c.elf" \
    > "$stage/out" || result=$?
test "$result" = 70
{
    for program in c cpp; do
        printf 'check:87: check: assertion failed: value %% 2 == 1\nC vessel aborted'
    done
    printf '%s:91: long_check: assertion failed: 0\nC vessel aborted' "$long_file"
    printf 'cleanup\ncleanup\n'
} | cmp - "$stage/out"
python3 -B - "$stage/session.jsonl" <<'PY'
import json
import sys

with open(sys.argv[1]) as source:
    statuses = [row["code"] for row in map(json.loads, source)
                if row["event"] == "kernel.console_vessel.exited"]
if statuses != [70, 70, 70, 0, 0]:
    raise SystemExit(f"Unexpected assertion statuses {statuses}")
PY
echo 'C and C++ assertions diagnosed failures, skipped cleanup and allowed fresh launches.'
