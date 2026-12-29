#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/cmake proof.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
export NIL_SDK
NIL_SDK=$(realpath -e "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}")
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
kit="$stage/relocated kit"
mkdir -p "$kit/code" "$kit/.execute/toolchain"
cp dimension "$kit/"
cp -R code/{kit,anomalous.rite} "$kit/code/"
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    export ANOMALOUS_ROOT
    ANOMALOUS_ROOT=$(realpath -e "$ANOMALOUS_ROOT")
    "$kit/dimension" vessel-install
    "$kit/dimension" vessel-install
else
    source code/kit/vessel-profile.sh
    cp -R "$(dimension_installed_profile "$PWD")" "$kit/.execute/toolchain/"
fi
if [[ ${ANOMALOUS_TEST_GXX:-0} == 1 ]]; then
    TMPDIR="$stage" ./dimension c++ --libstdc++ -MD -MP -MF "$stage/sample result.d" \
        -c code/examples/samples.cpp -o "$stage/sample.o"
    if grep -q 'dimension-cxx[.]' "$stage/sample result.d"; then exit 1; fi
    grep -q '/bits/stl_algobase.h:' "$stage/sample result.d"
    grep -q '/limits:' "$stage/sample result.d"
fi
cp -R code/examples/count "$stage/user project"
project="$stage/user project"
# A private header affects the C archive alone. The extra archive member
# cannot be linked successfully and must stay out of the executable.
sed -i '1i #include "detail header.h"' "$project/counter.c"
echo '#define KEEP_COUNTER 1' > "$project/detail header.h"
echo 'target_sources(counter PRIVATE unused.c)' >> "$project/CMakeLists.txt"
echo 'extern int missing(void); int unused(void) { return missing(); }' > "$project/unused.c"
(
    unset ANOMALOUS_ROOT
    cd "$stage"
    for generator in Ninja 'Unix Makefiles'; do
        cmake -G "$generator" -B "$generator" -S "$project" --toolchain "$kit/code/kit/anomalous.cmake"
        cmake --build "$generator" --parallel 2
        test -x "$generator/count.elf"
        [[ -z $(nm -u "$generator/count.elf") ]]
    done
    cmp Ninja/count.elf 'Unix Makefiles/count.elf'
    cd Ninja
    object=CMakeFiles/counter.dir/counter.c.obj
    main=CMakeFiles/count.dir/main.cpp.obj
    cp -p "$object" before.o
    cp -p "$main" before-main.o
    cp -p count.elf before.elf
    ninja > rebuild.log
    grep -q 'no work to do' rebuild.log
    echo '#error deliberate failure' >> "$project/detail header.h"
    if ninja > error.log 2>&1; then exit 1; fi
    grep -q 'deliberate failure' error.log
    cmp before.o "$object"
    cmp before.elf count.elf
    echo '#define KEEP_COUNTER 2' > "$project/detail header.h"
    ninja > rebuild.log
    [[ $object -nt before.o && count.elf -nt before.elf && ! $main -nt before-main.o ]]
    cmp count.elf before.elf
    ninja > rebuild.log
    grep -q 'no work to do' rebuild.log

    # Startup must pull the requested entry from an archive, even when
    # no ordinary object refers to it. Keep the broken member unselected.
    ar rcs libentry.a "$main"
    "$kit/dimension" vessel-link --main-void -o archived.elf libcounter.a libentry.a
    cmp before.elf archived.elf
    echo 'int main(void) { return 0; }' > entry.c
    "$kit/dimension" cc -c entry.c -o entry.o
    ar rcs libc-entry.a entry.o
    "$kit/dimension" vessel-link --main-void -o c.elf libc-entry.a
    echo 'int anomalous_main(void) { return 0; }' > native.c
    "$kit/dimension" cc -c native.c -o native.o
    ar rcs libnative.a native.o
    "$kit/dimension" vessel-link -o native.elf libnative.a
    # A direct main wins over an unused alternative in a library.
    "$kit/dimension" vessel-link --main-void -o direct.elf "$main" libc-entry.a libcounter.a
    cmp before.elf direct.elf
    if "$kit/dimension" vessel-link --main-void -o count.elf libentry.a libc-entry.a libcounter.a > error.log 2>&1; then exit 1; fi
    grep -q 'ambiguous C and C++ entry points' error.log
    cmp before.elf count.elf

    # Only the installed copy is changed. A damaged binding must not
    # replace the previously approved application.
    source "$kit/code/kit/vessel-profile.sh"
    echo '# damaged' >> "$(dimension_installed_profile "$kit")/entry.S"
    if "$kit/dimension" vessel-link --main-void -o count.elf "$main" libcounter.a > error.log 2>&1; then exit 1; fi
    grep -q 'profile differs' error.log
    cmp before.elf count.elf
)
echo 'Ninja and Make agree. Selective rebuild, failed compile, archive entry selection and offline binding checks passed.'
mv -fT "$stage/Ninja/count.elf" build/count.elf
