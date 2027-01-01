#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Build only the library sections needed by this set of object files.
# The final link must still inspect every application section and import.
set -euo pipefail
export LC_ALL=C
root=$(cd "$(dirname "$0")/../.." && pwd -P)
layout=()
case ${1:-} in
    --large) layout=(-DANOMALOUS_CONSOLE_LARGE=1); shift ;;
    --expanded) layout=(-DANOMALOUS_CONSOLE_EXPANDED=1); shift ;;
esac
startup=()
if [[ ${1:-} == --startup ]]; then startup=(-DANOMALOUS_STARTUP=1); shift; fi
writable=()
case ${1:-} in
    --writable) writable=(-DANOMALOUS_WRITABLE=1 -fdata-sections); shift ;;
    --writable-64k) writable=(-DANOMALOUS_WRITABLE=2 -fdata-sections); shift ;;
esac
arena=()
if [[ ${1:-} == --arena-usage ]]; then arena=(-DANOMALOUS_ARENA_USAGE=1); shift; fi
heap=()
if [[ ${1:-} == --heap-usage ]]; then heap=(-DANOMALOUS_HEAP_USAGE=1 -fdata-sections); shift; fi
lifetimes=()
case ${1:-} in
    --static-lifetimes) lifetimes=(-DANOMALOUS_LIFETIMES=1 -DANOMALOUS_STATIC_GUARDS=1); shift ;;
    --static-guards) lifetimes=(-DANOMALOUS_STATIC_GUARDS=1); shift ;;
esac
cpu=()
if [[ ${1:-} == --x87-sse2 ]]; then cpu=(--x87-sse2); shift; fi
rtti=()
if [[ ${1:-} == --rtti ]]; then rtti=(--rtti); shift; fi
exceptions=()
callbacks=()
if [[ ${1:-} == --exceptions ]]; then
    exceptions=(--exceptions --x87-sse2)
    callbacks=(--unwind-tables --x87-sse2)
    shift
fi
work=$1; shift
sources=$root/code/kit/freestanding
"$root/dimension" cc -ffunction-sections -c "$sources/string.c" -o "$work/string.o"
"$root/dimension" cc "${cpu[@]}" -ffunction-sections "${writable[@]}" -c "$sources/stdio.c" -o "$work/stdio.o"
"$root/dimension" cc -ffunction-sections "${layout[@]}" "${heap[@]}" -c "$sources/alloc.c" -o "$work/alloc.o"
"$root/dimension" c++ "${exceptions[@]}" -ffunction-sections -c "$sources/new.cpp" -o "$work/new.o"
env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG "$root/dimension" c++ \
    "${rtti[@]}" "${exceptions[@]}" -ffunction-sections -fdata-sections -c "$sources/terminate.cpp" -o "$work/terminate.o"
"$root/dimension" cc -ffunction-sections -c "$sources/integer.c" -o "$work/integer.o"
# A comparator can throw through the C sorting and searching routines.
"$root/dimension" cc "${callbacks[@]}" -ffunction-sections -c "$sources/sort.c" -o "$work/sort.o"
"$root/dimension" cc -ffunction-sections "${startup[@]}" "${writable[@]}" -c "$sources/file.c" -o "$work/file.o"
"$root/dimension" cc -ffunction-sections "${layout[@]}" "${startup[@]}" -c "$sources/input.c" -o "$work/input.o"
"$root/dimension" cc -Os -ffunction-sections -fdata-sections "${startup[@]}" "${writable[@]}" -c "$sources/startup.c" -o "$work/startup.o"
"$root/dimension" cc -ffunction-sections -c "$sources/ctype.c" -o "$work/ctype.o"
"$root/dimension" cc -ffunction-sections "${writable[@]}" -c "$sources/write.c" -o "$work/write.o"
"$root/dimension" cc -ffunction-sections -fdata-sections "${lifetimes[@]}" "${writable[@]}" "${arena[@]}" "${heap[@]}" -c "$sources/exit.c" -o "$work/exit.o"
"$root/dimension" cc -ffunction-sections -c "$sources/assert.c" -o "$work/assert.o"
for name in calendar strftime; do
    "$root/dimension" cc -Os -ffunction-sections -fdata-sections -c "$sources/$name.c" -o "$work/$name.o"
done
"$root/dimension" cc "${cpu[@]}" -Os -ffunction-sections -fdata-sections -c "$sources/time.c" -o "$work/time.o"
as --64 --fatal-warnings -o "$work/setjmp.o" "$sources/setjmp.S"
library=("$work/string.o" "$work/stdio.o" "$work/alloc.o" "$work/new.o" "$work/terminate.o"
         "$work/integer.o" "$work/sort.o" "$work/file.o" "$work/input.o" "$work/ctype.o" "$work/write.o"
         "$work/exit.o" "$work/assert.o" "$work/startup.o"
         "$work/calendar.o" "$work/strftime.o" "$work/time.o" "$work/setjmp.o")
if (( ${#writable[@]} )); then
    "$root/dimension" cc -Os -ffunction-sections -fdata-sections "${writable[@]}" -c "$sources/writable.c" -o "$work/writable.o"
    library+=("$work/writable.o")
fi
if (( ${#cpu[@]} )); then
    for name in math float_parse; do
        "$root/dimension" cc "${cpu[@]}" -Os -ffunction-sections -fdata-sections -c "$sources/$name.c" -o "$work/$name.o"
        library+=("$work/$name.o")
    done
fi
if (( ${#rtti[@]} )); then
    if (( ${#exceptions[@]} )); then
        "$root/code/kit/vessel-unwind.sh" "$work"
        library+=("$work"/{UnwindRegistersSave,UnwindRegistersRestore,libunwind,UnwindLevel1}.o
                  "$work"/{cxa_exception,cxa_exception_storage,cxa_personality,stdlib_exception,exceptions,stdexcept}.o)
        rtti=("${exceptions[@]}")
    fi
    # Keep the ABI implementation independent of the application's GNU
    # header selection. Only referenced sections enter the guest.
    abi=$root/code/kit/llvm/libcxxabi
    for source in "$abi"/src/{private_typeinfo,stdlib_typeinfo}.cpp "$sources/rtti.cpp"; do
        name=${source##*/}
        object=$work/${name%.cpp}.o
        env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG "$root/dimension" c++ "${rtti[@]}" \
            "-ffile-prefix-map=$abi=/llvm/libcxxabi" -I "$abi/include" -I "$abi/src" -DNDEBUG -Os -ffunction-sections -fdata-sections -c "$source" -o "$object"
        library+=("$object")
    done
fi
# Compute roots from unresolved application references, including C++
# operator names. Never pass user objects to the section-collecting link.
nm --format=posix -g -- "$@" > "$work/application.nm"
nm --format=posix -g --defined-only -- "${library[@]}" > "$work/library.nm"
awk '$2 == "U" { print $1 }' "$work/application.nm" | sort -u > "$work/imports"
# GNU nm marks undefined weak references with a lowercase w or v. They
# cannot satisfy a strong import in another translation unit.
awk '$2 ~ /^[A-Za-z]$/ && $2 !~ /^[Uwv]$/ { print $1 }' "$work/application.nm" | sort -u > "$work/defined"
awk '$2 ~ /^[TR]$/ { print $1 }' "$work/library.nm" | sort -u > "$work/exports"
comm -23 "$work/imports" "$work/defined" | comm -12 - "$work/exports" > "$work/roots"
roots=()
while IFS= read -r symbol; do roots+=("--undefined=$symbol"); done < "$work/roots"
# NIL can reinstall the same region or restart a context with the same
# high-water mark. Intercept both lifecycle boundaries only for programs
# that use allocation. The final link sees the original NIL imports.
: > "$work/heap.ldflags"
nm --format=posix -g --defined-only -- "$work/alloc.o" "$work/new.o" |
    awk '$2 == "T" { print $1 }' | sort -u > "$work/heap-exports"
comm -12 "$work/roots" "$work/heap-exports" > "$work/heap-roots"
# Exception objects can use the arena even without a direct call to new.
if [[ -s $work/heap-roots ]] || (( ${#exceptions[@]} )); then
    for symbol in nyrt_heap_init nyrt_context_end; do
        roots+=("--undefined=__wrap_$symbol")
        printf '%s\n' "--wrap=$symbol" >> "$work/heap.ldflags"
    done
fi
# Write back the output and measure memory after normal handlers and destructors.
# The existing Ny failure hook bypasses this frame on abort.
if (( ${#writable[@]} || ${#arena[@]} || ${#heap[@]} )) || grep -Eq '^(__cxa_atexit|atexit|at_quick_exit|exit|quick_exit|_Exit)$' "$work/roots"; then
    roots+=(--undefined=__wrap_anomalous_main)
    echo '--wrap=anomalous_main' >> "$work/heap.ldflags"
fi
if (( ${#roots[@]} )); then
    ld -r --gc-sections --fatal-warnings "${roots[@]}" "${library[@]}" -o "$work/selected.o"
    # An application may implement a transitive dependency, such as
    # malloc used by operator new. Keep its definition authoritative.
    comm -12 "$work/defined" "$work/exports" > "$work/replacements"
    if [[ -s $work/replacements ]]; then
        objcopy --weaken-symbols="$work/replacements" "$work/selected.o"
    fi
    # The final binding was selected from the application's own inputs.
    # Library implementation details must not contribute additional markers.
    if (( ${#cpu[@]} )); then
        objcopy --strip-symbol=__dimension_x87_sse2 "$work/selected.o"
    fi
    if (( ${#rtti[@]} )); then
        objcopy --strip-symbol=__dimension_rtti "$work/selected.o"
    fi
    if (( ${#exceptions[@]} )); then
        objcopy --strip-symbol=__dimension_exceptions "$work/selected.o"
    fi
    ar rcs "$work/libvessel.a" "$work/selected.o"
else
    ar rcs "$work/libvessel.a"
fi
