#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
kit=$PWD/dimension
mkdir -p build
stage=$(mktemp -d "$PWD/build/GNU headers.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cxx=("$kit" c++ --make --libstdc++)
strict=(-Wall -Wextra -Werror -pedantic-errors)
"${cxx[@]}" --version | grep -Fq nilcc
# Both include orders must expose the same C++ and C declarations.
cat > "$stage/defaults.h" <<'CPP'
#include <cstdlib>
#include <cstdio>
#include <charconv>
#include <string>
#include <system_error>
#include <new>
CPP
cat > "$stage/containers.h" <<'CPP'
#include <memory>
#include <vector>
#include <string_view>
#include <algorithm>
CPP
for order in 'defaults containers' 'containers defaults'; do
    {
        for group in $order; do cat "$stage/$group.h"; done
        cat <<'CPP'
static_assert(!__STDC_HOSTED__ && !_GLIBCXX_HOSTED);
static_assert(EXIT_SUCCESS == 0 && EXIT_FAILURE != 0);
using abort_type = decltype(&std::abort);
int parse(std::string_view field, std::vector<int> &values) {
    int n;
    auto result = std::from_chars(field.data(), field.data() + field.size(), n);
    if (result.ec != std::errc{} || result.ptr != field.data() + field.size())
        return EXIT_FAILURE;
    values.push_back(n);
    return std::printf("%zu\n", values.size()) < 0;
}
CPP
    } > "$stage/mixed.cpp"
    "${cxx[@]}" "${strict[@]}" -std=c++23 -fsyntax-only "$stage/mixed.cpp"
done
for test in alloc streams sort integer strings charconv; do
    "${cxx[@]}" "${strict[@]}" -fsyntax-only "code/tests/$test.cpp"
done

# Exercise integer parsing and streams together, including a real link.
env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG \
    "$kit" c++ --make --native code/examples/total.cpp -o "$stage/default-total.elf"
"${cxx[@]}" --native code/examples/total.cpp -o "$stage/gnu-total.elf"
cmp "$stage/default-total.elf" "$stage/gnu-total.elf"

# Changing profiles must not change the approved mixed C and C++ counter.
cp -R code/examples/count "$stage/project"
cp code/examples/percentiles.cpp "$stage/project/"
cat >> "$stage/project/CMakeLists.txt" <<'CMAKE'
if(ANOMALOUS_GNU_HEADERS)
    include(CheckCXXSourceCompiles)
    check_cxx_source_compiles("#include <vector>
int main() { std::vector<int> a{1, 2}; return a.front(); }" vector_supported)
    if(NOT vector_supported)
        message(FATAL_ERROR "GNU headers missing from the C++ compiler check")
    endif()
    add_executable(percentiles percentiles.cpp)
    target_link_options(percentiles PRIVATE --large)
endif()
CMAKE
"$kit" c++ --libstdc++ -c code/examples/percentiles.cpp -o "$stage/stats.o"
"$kit" vessel-link --large --main-void -o "$stage/stats.elf" "$stage/stats.o"
"${cxx[@]}" --large code/examples/percentiles.cpp -o "$stage/direct-stats.elf"
cmp "$stage/stats.elf" "$stage/direct-stats.elf"
"${cxx[@]}" code/examples/count/{main.cpp,counter.c} -o "$stage/direct-count.elf"
make -j2 -C "$stage/project" "CC='$kit' cc --make" "CXX='$kit' c++ --make --libstdc++"
cmp "$stage/direct-count.elf" "$stage/project/count"
for opt in ON OFF ON; do
    cmake -G Ninja -S "$stage/project" -B "$stage/cmake" --toolchain "$PWD/code/kit/anomalous.cmake" \
        -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DANOMALOUS_GNU_HEADERS="$opt"
    cmake --build "$stage/cmake" --parallel 2
    cmp "$stage/direct-count.elf" "$stage/cmake/count.elf"
    if [[ $opt == ON ]]; then cmp "$stage/stats.elf" "$stage/cmake/percentiles.elf"; fi
    python3 -B - "$stage/cmake/compile_commands.json" "$opt" <<'PY'
import json
from pathlib import Path
import shlex
import sys
for entry in json.loads(Path(sys.argv[1]).read_text()):
    gnu = sys.argv[2] == 'ON' and entry['file'].endswith('.cpp')
    if shlex.split(entry['command']).count('--libstdc++') != int(gnu):
        raise SystemExit(f'Wrong header selection in {entry["command"]}')
PY
done
if "$kit" cc --make --libstdc++ -c code/examples/hello.c -o "$stage/bad.o" 2> "$stage/error"; then exit 1; fi
grep -q 'requires the C++ driver' "$stage/error"
echo 'GNU and Dimension headers compose. Make, CMake and direct builds agree after reconfiguration.'
