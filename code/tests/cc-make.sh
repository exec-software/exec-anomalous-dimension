#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
kit=$PWD/dimension
export NIL_SDK
NIL_SDK=$(realpath -e "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}")
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    ANOMALOUS_ROOT=$(realpath -e "$ANOMALOUS_ROOT")
    export ANOMALOUS_ROOT
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/make proof.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"
export TMPDIR=$stage

# The built-in %.o rules and %: %.o link rule supply the recipes.
cat > Makefile <<'MAKE'
CPPFLAGS = -I "user headers" -D EXPECTED=42
CFLAGS = -Wall -Werror -MMD -MP -g
CXXFLAGS = $(CFLAGS)
LDFLAGS = --main demo
demo: demo.o answer.o
-include demo.d answer.d
MAKE
mkdir 'user headers' 'static libs'
echo '#define NUMBER 17' > 'user headers/value.h'
echo '#include "value.h"
int answer(void) { return NUMBER; }' > answer.c
cat > demo.cpp <<'CPP'
extern "C" int answer(void);
int main(int argc, char **argv) {
    return argc == 1 && argv[0][0] == 'd' && answer() == EXPECTED ? 0 : 1;
}
CPP
build=(make -j2 "CC='$kit' cc --make" "CXX='$kit' c++ --make" demo)
"${build[@]}"
"${build[@]}" -q
test -s demo.d
grep -Fq 'user\ headers/value.h' answer.d
cp -p demo.o first-main.o
cp -p answer.o first-answer.o
cp demo first.elf
echo '#define NUMBER 42' > 'user headers/value.h'
"${build[@]}"
"${build[@]}" -q
[[ answer.o -nt first-answer.o && ! demo.o -nt first-main.o ]]
if cmp -s first.elf demo; then exit 1; fi
address=$(nm -P demo | awk '$1 == "answer" { print $3 }')
"$kit" vessel-addr2line demo "$address" > source.log
grep -Eq 'answer\.c:[1-9]' source.log

# Direct invocation can compile both languages or reuse a static archive.
cc=("$kit" cc --make)
"${cc[@]}" -I 'user headers' -DEXPECTED=42 -g demo.cpp answer.c --main demo -o combined.elf
cmp demo combined.elf
rm answer.o answer.d
"${cc[@]}" -c -MD -I'user headers' -g answer.c
grep -q '^answer.o:' answer.d
ar rcs 'static libs/libanswer.a' answer.o
"${cc[@]}" --main demo -L 'static libs' demo.o -lanswer -o named.elf
"${cc[@]}" -o explicit.elf demo.o 'static libs/libanswer.a' --main demo
cmp named.elf explicit.elf
"${cc[@]}" -O2 -g --main demo -o repeated demo.o answer.o
cmp repeated demo
cp answer.c saved.c
if "${cc[@]}" -o answer.c demo.o answer.o >error.log 2>&1; then exit 1; fi
cmp saved.c answer.c
ln -s answer.c linked
if "${cc[@]}" -o linked demo.o answer.o >error.log 2>&1; then exit 1; fi
cmp saved.c linked
echo 'int main(void) { return 0; }' > simple.c
"${cc[@]}" simple.c -o simple.elf
echo 'int anomalous_main(void) { return 0; }' > native.c
"${cc[@]}" --native -o native.elf native.c

refuse() {
    if "${cc[@]}" "$@" > error.log 2>&1; then
        echo "Unexpected success for $*" >&2
        exit 1
    fi
    [[ -s error.log ]]
    cmp demo combined.elf
}
refuse --host simple.c -o combined.elf
refuse -fPIC simple.c -o combined.elf
refuse -fPIC demo.o answer.o -o combined.elf
refuse -Wl,-rpath,. demo.o -o combined.elf
refuse -c demo.o -o combined.elf
refuse --main-void --native simple.c -o combined.elf
refuse simple.c -o combined.elf -o duplicate.elf
refuse -MMD simple.c -o combined.elf
refuse simple.c
[[ ! -e a.out && ! -e duplicate.elf ]]
echo 'GNU Make recipes, selective rebuilds, debug lookup, direct source and archive links and failed commands passed.'

# The shipped project uses ordinary compiler and archive variables.
# Three build paths must yield one guest file suitable for one approval.
root=$(dirname "$kit")
cp -R "$root/code/examples/count" counter
make -C counter -j2 "CC='$kit' cc --make" "CXX='$kit' c++ --make"
"${cc[@]}" -g counter/main.cpp counter/counter.c -o combined-count.elf
cmake -G Ninja -S counter -B ninja --toolchain "$root/code/kit/anomalous.cmake"
cmake --build ninja --parallel 2
cmp counter/count combined-count.elf
cmp counter/count ninja/count.elf
echo 'GNU Make, CMake and the direct mixed-language build produced the same ELF.'
