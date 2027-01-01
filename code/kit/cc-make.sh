#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Adapt GNU Make's compile and link recipes to Dimension's explicit phases.
set -euo pipefail
fail() { printf 'dimension --make: %s\n' "$*" >&2; exit 2; }
kit=$(cd "$(dirname "$0")/../.." && pwd -P)/dimension
language=$1; shift
profile=()
if [[ ${1:-} == --libstdc++ ]]; then
    [[ $language == c++ ]] || fail '--libstdc++ requires the C++ driver'
    profile=(--libstdc++)
    shift
fi
if (( $# == 1 )); then
    case $1 in --version|--help|-h) exec "$kit" "$language" "$1" ;; esac
fi
cxxflags=()
phase= output= deps= depfile=
layout=() headers=() heap=() arena=() usage=() startup=() writable=() entry=() flags=() inputs=() sources=()
while (( $# )); do
    arg=$1; shift
    case $arg in
        -o|-I|-isystem|-D|-U|-MF|-MT|-MQ|-L|-l|--main|--stack-usage)
            [[ -n ${1:-} && $1 != @* && ( $1 != -* || $1 == - ) ]] || fail "missing argument for $arg"
            value=$1; shift ;;
    esac
    case $arg in
        -c|-S|-E|-fsyntax-only)
            [[ -z $phase ]] || fail 'select one compilation phase'
            phase=$arg ;;
        -o)
            [[ -z $output ]] || fail 'duplicate -o'
            output=$value ;;
        --compact-headers)
            (( ! ${#headers[@]} )) || fail 'duplicate --compact-headers'
            headers=("$arg") ;;
        --heap-usage)
            (( ! ${#heap[@]} )) || fail 'duplicate --heap-usage'
            heap=("$arg") ;;
        --arena-usage)
            (( ! ${#arena[@]} )) || fail 'duplicate --arena-usage'
            arena=("$arg") ;;
        --stack-usage)
            (( ! ${#usage[@]} )) || fail 'duplicate --stack-usage'
            usage=("$arg" "$value") ;;
        --writable|--writable-64k)
            (( ! ${#writable[@]} )) || fail 'duplicate --writable'
            writable=("$arg") ;;
        --startup)
            (( ! ${#startup[@]} )) || fail 'duplicate --startup'
            startup=("$arg") ;;
        --large|--expanded)
            (( ! ${#layout[@]} )) || fail "select one memory layout"
            layout=("$arg") ;;
        --main|--main-void|--native)
            (( ! ${#entry[@]} )) || fail 'select one entry point'
            entry=("$arg")
            if [[ $arg == --main ]]; then entry+=("$value"); fi ;;
        -L|-l) inputs+=("$arg$value") ;;
        -L*|-l*) inputs+=("$arg") ;;
        -I|-isystem|-D|-U) flags+=("$arg" "$value") ;;
        -MD|-MMD|-MP) deps=1; flags+=("$arg") ;;
        -MF|-MT|-MQ)
            deps=1
            if [[ $arg == -MF ]]; then depfile=$value; fi
            flags+=("$arg" "$value") ;;
        --x87-sse2|--unwind-tables) flags+=("$arg") ;;
        --rtti|--exceptions)
            [[ $language == c++ ]] || fail "$arg requires freestanding C++"
            [[ " ${cxxflags[*]} " != *" $arg "* ]] || fail "duplicate $arg"
            cxxflags+=("$arg") ;;
        --*|-h|@*) fail "unsupported argument: $arg" ;;
        -) sources+=("${#inputs[@]}"); inputs+=("$arg") ;;
        -*) flags+=("$arg") ;;
        *.o|*.obj|*.a) inputs+=("$arg") ;;
        *.c|*.C|*.cc|*.cpp|*.cxx|*.c++) sources+=("${#inputs[@]}"); inputs+=("$arg") ;;
        *) fail "expected a C/C++ source, object or static library: $arg" ;;
    esac
done

if [[ -n $phase ]]; then
    (( ${#sources[@]} == 1 && ${#inputs[@]} == 1 && ! ${#entry[@]} && ! ${#layout[@]} && ! ${#headers[@]} && ! ${#startup[@]} && ! ${#writable[@]} && ! ${#arena[@]} && ! ${#heap[@]} && ! ${#usage[@]} )) || fail 'compile one source without link options'
    if [[ -z $output && ( $phase == -c || $phase == -S ) ]]; then
        name=${inputs[0]##*/}
        [[ $name != - ]] || fail 'specify -o for standard input'
        output=${name%.*}.o
        if [[ $phase == -S ]]; then output=${name%.*}.s; fi
    fi
    if [[ -n $output ]]; then flags+=(-o "$output"); fi
    if [[ -n $deps && -z $depfile ]]; then
        name=${output##*/}
        flags+=(-MF "${output%"$name"}${name%.*}.d")
    fi
    exec "$kit" "$language" "${profile[@]}" "${cxxflags[@]}" "$phase" "${flags[@]}" "${inputs[0]}"
fi

[[ -n $output ]] || fail 'linking requires -o PROGRAM'
[[ -z $deps ]] || fail 'generate dependencies when compiling objects with -c'
# Some projects also pass CFLAGS or CXXFLAGS when linking objects.
# Ask the real target driver to validate them, even without a source.
if (( ! ${#sources[@]} && (${#flags[@]} || ${#cxxflags[@]}) )); then
    printf 'typedef int dimension_link_check;\n' | "$kit" "$language" "${profile[@]}" "${cxxflags[@]}" -fsyntax-only "${flags[@]}" -
fi
if (( ! ${#entry[@]} )); then entry=(--main-void); fi
if [[ ${entry[0]} == --native ]]; then entry=(); fi

# Replace each source in place so libraries keep their original positions.
if (( ${#sources[@]} )); then
    stage=$(mktemp -d -- "${TMPDIR:-/tmp}/dimension-make.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    for index in "${sources[@]}"; do
        case ${inputs[index]} in
            *.c) compiler=cc ;;
            -) compiler=$language ;;
            *) compiler=c++ ;;
        esac
        selection=()
        if [[ $compiler == c++ ]]; then
            selection=("${profile[@]}" "${cxxflags[@]}")
        elif [[ " ${cxxflags[*]} " == *" --exceptions "* && " ${flags[*]} " != *" --unwind-tables "* ]]; then
            selection=(--unwind-tables)
        fi
        "$kit" "$compiler" "${selection[@]}" -c "${flags[@]}" "${inputs[index]}" -o "$stage/$index.o"
        inputs[index]=$stage/$index.o
    done
fi
"$kit" vessel-link "${entry[@]}" "${layout[@]}" "${headers[@]}" "${startup[@]}" "${writable[@]}" "${arena[@]}" "${heap[@]}" "${usage[@]}" -o "$output" "${inputs[@]}"
