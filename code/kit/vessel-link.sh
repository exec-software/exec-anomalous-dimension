#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Build a link-time artifact. Admission remains a separate OS operation.
set -euo pipefail
fail() { printf 'dimension vessel-link: %s\n' "$*" >&2; exit 1; }
root=$(cd "$(dirname "$0")/../.." && pwd -P)
sdk=$1; shift
entry=()
cxx_entry=
layout=()
headers=()
startup=()
writable=()
pattern=
arena=()
heap=()
# Resolve names ourselves, never passing search paths or library options
# to the host linker. Each -L applies to the whole link, including earlier
# -l operands. Preserve directory order and the position of each archive.
output=
search=()
inputs=()
while (( $# )); do
    input=$1; shift
    if [[ $input == -L || $input == -l ]]; then
        [[ -n ${1:-} && $1 != -* ]] || fail "missing argument for $input"
        input+=$1; shift
    fi
    case $input in
        --main|--main-void)
            [[ -z $cxx_entry ]] || fail 'select one entry point'
            if [[ $input == --main ]]; then
                [[ ${1:-} =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,62}$ ]] ||
                    fail 'expected --main NAME with a simple program name of up to 63 bytes'
                entry=("-DANOMALOUS_PROGRAM_NAME=\"$1\"")
                cxx_entry=_Z4mainiPPc
                shift
            else
                entry=(-DANOMALOUS_MAIN_VOID=1)
                cxx_entry=_Z4mainv
            fi ;;
        --compact-headers)
            (( ! ${#headers[@]} )) || fail 'duplicate --compact-headers'
            headers=(--defsym anomalous_ny_compact_headers=1) ;;
        --heap-usage)
            (( ! ${#heap[@]} )) || fail 'duplicate --heap-usage'
            heap=("$input") ;;
        --arena-usage)
            (( ! ${#arena[@]} )) || fail 'duplicate --arena-usage'
            arena=("$input") ;;
        --stack-usage)
            [[ -z $pattern && ( ${1:-} == 0xa5 || ${1:-} == 0x5a ) ]] ||
                fail 'expected one --stack-usage 0xa5 or --stack-usage 0x5a'
            pattern=$1; shift ;;
        --writable|--writable-64k)
            (( ! ${#writable[@]} )) || fail 'duplicate --writable'
            writable=("$input") ;;
        --startup)
            (( ! ${#startup[@]} )) || fail 'duplicate --startup'
            startup=("$input") ;;
        --large|--expanded)
            (( ! ${#layout[@]} )) || fail 'select one memory layout'
            layout=("$input") ;;
        -o)
            [[ -z $output && -n ${1:-} && $1 != -* ]] || fail 'expected one -o PROGRAM'
            output=$1; shift
            # Conventional Make targets may have no suffix. Refuse source
            # and object filenames as link destinations.
            [[ $output == *.elf || ${output##*/} != *.* ]] || fail 'expected an extensionless output or .elf'
            ;;
        -L*) search+=("${input#-L}") ;;
        -l*)
            [[ ${input#-l} =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.+-]*$ ]] || fail "invalid library name: $input"
            inputs+=("$input") ;;
        -*) fail "unsupported linker option: $input" ;;
        *) inputs+=("$input") ;;
    esac
done
[[ -n $output && ${#inputs[@]} -gt 0 ]] || fail 'expected -o OUTPUT.elf INPUT.o|LIBRARY.a|-lNAME [...]'
[[ ! -L $output && ( ! -e $output || -f $output ) ]] || fail "expected a file: $output"
if (( ${#startup[@]} )); then
    (( ${#entry[@]} )) || fail '--startup requires --main NAME or --main-void'
    entry+=(-DANOMALOUS_STARTUP=1)
fi
if (( ${#writable[@]} )); then
    [[ ${startup[0]:-} == --startup && ${layout[0]:-} == --expanded ]] ||
        fail "${writable[0]} requires --startup and --expanded"
fi
objects=()
direct=()
archives=()
for input in "${inputs[@]}"; do
    if [[ $input == -l* ]]; then
        name=lib${input#-l}.a
        input=
        for directory in "${search[@]}"; do
            if [[ -f $directory/$name ]]; then
                input=$directory/$name
                break
            fi
        done
        [[ -n $input ]] || fail "cannot find $name in explicit -L directories"
    fi
    [[ -f $input ]] || fail "missing input: $input"
    [[ $input == /* ]] || input=$PWD/$input
    case $input in
        *.o|*.obj) direct+=("$input") ;;
        *.a)
            ar t "$input" >/dev/null || fail "expected a static archive: $input"
            archives+=("$input") ;;
        *) fail "expected an object or static library: $input" ;;
    esac
    objects+=("$input")
done
source "$root/code/kit/vessel-profile.sh"
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    vessel=$(dimension_vessel_source)
else
    vessel=$(dimension_installed_profile "$root")
    [[ $(dimension_verify_profile "$vessel") == "${vessel##*/}" ]] || fail "installed profile differs"
fi
runtime=$sdk/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $runtime ]]; then runtime=$sdk/libnilruntime_freestanding.a; fi
[[ -x $sdk/nilcompiler && -x $sdk/nilassembler && -f $runtime ]] || fail 'an LLVM NIL SDK with the freestanding archive is required'
# A failed compiler, missing import or rejected layout leaves the old ELF intact.
work=$(mktemp -d -- "$(dirname -- "$output")/.vessel-link.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
"$sdk/nilcompiler" -q --no-bundle --no-stdlib -o "$work/entry.nil" "$root/code/kit/entry.ny"
"$sdk/nilassembler" --unmanaged --freestanding --no-red-zone --code-model large \
    -o "$work/ny.o" "$work/entry.nil" >/dev/null
assembler=()
profile=compact
if (( ${#layout[@]} )); then
    profile=${layout[0]#--}
    assembler=(--defsym "anomalous_console_${profile}=1")
fi
as --64 --fatal-warnings "${assembler[@]}" "${headers[@]}" -o "$work/entry.o" "$vessel/entry.S"
if (( ${#headers[@]} )); then
    # GNU as accepts --defsym even when an older binding ignores it.
    size -A "$work/entry.o" > "$work/entry.size"
    awk '$1 == ".text.ny_vessel_header" && $2 > 0 { found = 1 } END { exit !found }' "$work/entry.size" ||
        fail 'the installed Ny binding does not support --compact-headers'
fi
if (( ${#layout[@]} )); then
    nm -P -g --defined-only "$work/entry.o" > "$work/entry.nm"
    grep -Eq "^anomalous_ny_vessel_${profile} A 1( |$)" "$work/entry.nm" ||
        fail "the installed Ny binding does not support --$profile"
fi
# Freestanding Clang gives ordinary C++ main the target's Itanium
# linkage. Match only the requested signature, or the native C entry.
entry_symbol() {
    if (( ! $# )); then return 0; fi
    nm -P -g --defined-only -- "$@" > "$work/defined.nm" || fail 'cannot inspect input symbols'
    if [[ -z $cxx_entry ]]; then
        if grep -Eq '^anomalous_main [TW] ' "$work/defined.nm"; then echo anomalous_main; fi
    elif grep -Eq "^$cxx_entry [TW] " "$work/defined.nm"; then
        if grep -Eq '^main [TW] ' "$work/defined.nm"; then fail 'ambiguous C and C++ entry points'; fi
        echo "$cxx_entry"
    elif grep -Eq '^main [TW] ' "$work/defined.nm"; then
        echo main
    fi
}
if (( ${#archives[@]} )); then
    # Startup is linked later. Seed its reference only when no ordinary
    # object supplies the entry, so an unused archive cannot override it.
    seed=()
    symbol=$(entry_symbol "${direct[@]}")
    if [[ -z $symbol ]]; then
        symbol=$(entry_symbol "${archives[@]}")
        if [[ -n $symbol ]]; then seed=("--undefined=$symbol"); fi
    fi
    # Keep all sections of selected members for the final layout checks.
    ld -r --fatal-warnings -nostdlib -o "$work/application.o" "${seed[@]}" --start-group "${objects[@]}" --end-group
    objects=("$work/application.o")
fi
# The launcher checks every matching symbol, including local definitions.
# Inspect only selected members, before adding the kit's own marker.
nm -P -- "${objects[@]}" > "$work/user.nm"
if [[ -n $pattern ]]; then
    if grep -q '^__dimension_measured_entry ' "$work/user.nm"; then
        fail 'application uses a reserved stack measurement symbol'
    fi
    stack=4096
    if [[ $profile == expanded ]]; then stack=65536; fi
    # Renaming only the freshly generated Ny object leaves the original
    # binding and the optional data-copy wrapper on the normal entry path.
    objcopy --redefine-sym __ny_entry=__dimension_measured_entry "$work/ny.o"
    as --64 --fatal-warnings --defsym "stack_bytes=$stack" --defsym "stack_pattern=$pattern" \
        -o "$work/stack.o" "$root/code/kit/vessel-stack.S"
    objects+=("$work/stack.o")
fi
rtti=()
if grep -q '^__dimension_rtti ' "$work/user.nm"; then
    awk '$1 == "__dimension_rtti" && ($2 != "a" || $3 != "1" || NF != 3) { exit 1 }' "$work/user.nm" ||
        fail 'invalid C++ RTTI object marker'
    rtti=(--rtti)
fi
version=1
cpu=()
if grep -q '^__dimension_x87_sse2 ' "$work/user.nm"; then
    # Only selected archive members contribute. Multiple local ABS markers
    # are normal when several translation units use the floating-point ABI.
    awk '$1 == "__dimension_x87_sse2" && ($2 != "a" || $3 != "1" || NF != 3) { exit 1 }' "$work/user.nm" ||
        fail 'invalid x87/SSE2 object marker'
    [[ $profile != compact ]] || fail '--x87-sse2 requires --large or --expanded'
    version=2
    cpu=(--x87-sse2)
fi
exceptions=()
if grep -q '^__dimension_exceptions ' "$work/user.nm"; then
    awk '$1 == "__dimension_exceptions" && ($2 != "a" || $3 != "1" || NF != 3) { exit 1 }' "$work/user.nm" ||
        fail 'invalid C++ exceptions object marker'
    (( ${#rtti[@]} && ${#cpu[@]} )) && [[ $profile == expanded ]] ||
        fail '--exceptions requires C++ RTTI, --x87-sse2 and --expanded'
    if grep -Eq '^__eh_frame_(hdr_)?(start|end) [^Uwv]' "$work/user.nm"; then
        fail 'application defines a reserved unwind boundary'
    fi
    exceptions=(--exceptions)
fi
if [[ $profile != compact ]] && grep -Eq "^anomalous_ny_vessel_${profile} [^Uwv]" "$work/user.nm"; then
    fail "application defines a reserved layout marker for $profile"
fi
if grep -Eq '^__dimension_startup_v1 [^Uwv]' "$work/user.nm"; then
    fail 'application defines the reserved startup marker'
fi
if grep -Eq '^__dimension_file_slot [^Uwv]' "$work/user.nm"; then
    fail 'application defines the reserved descriptor lookup'
fi
if grep -Eq '^__dimension_writable_v[12] [^Uwv]' "$work/user.nm"; then
    fail 'application defines the reserved writable marker'
fi
size -A -- "${objects[@]}" > "$work/sizes"
binding=$vessel/vessel.ld
if (( ${#exceptions[@]} )); then
    python3 -B "$root/code/kit/vessel_data.py" --unwind "$binding" "$work"
    binding=$work/unwind.ld
fi
lifetimes=()
# A native program can still initialize a trivial local static on demand.
# Guards alone need neither a constructor table nor a teardown boundary.
if grep -Eq '^__cxa_guard_(acquire|release|abort) U' "$work/user.nm"; then
    lifetimes=(--static-guards)
fi
if (( ${#entry[@]} )); then
    # Native anomalous_main retains the original binding contract. Only
    # adapted C and C++ entries know when to initialize application state.
    if grep -Eq '^(__dimension_init_(begin|end)|__dso_handle|__cxa_(atexit|guard_(acquire|release|abort))) [^Uwv]' "$work/user.nm"; then
        fail 'application defines a reserved lifetime symbol'
    fi
    if grep -Eq '^__cxa_atexit U' "$work/user.nm"; then
        lifetimes=(--static-lifetimes)
    fi
    if awk '$1 ~ /^[.]init_array([.]|$)/ && $2 > 0 { found = 1 } END { exit !found }' "$work/sizes"; then
        python3 -B "$root/code/kit/vessel_data.py" --init-array "$binding" "$work"
        binding=$work/constructors.ld
        entry+=(-DANOMALOUS_INIT_ARRAY=1)
    fi
    language=cc
    symbol=$(entry_symbol "${objects[@]}")
    if [[ $symbol == "$cxx_entry" ]]; then language=c++; fi
    NIL_SDK="$sdk" "$root/dimension" "$language" "${entry[@]}" -c "$root/code/kit/main.c" -o "$work/main.o"
    objects+=("$work/main.o")
fi
NIL_SDK="$sdk" "$root/code/kit/vessel-library.sh" "${layout[@]}" "${startup[@]}" "${writable[@]}" "${arena[@]}" "${heap[@]}" "${lifetimes[@]}" "${cpu[@]}" "${rtti[@]}" "${exceptions[@]}" "$work" "$work/entry.o" "$work/ny.o" "${objects[@]}"
# LLVM caches two frame-table pointers in initialized task state.
# Include only the runtime sections retained by the library link.
if (( ${#exceptions[@]} )); then
    size -A "$work/libvessel.a" >> "$work/sizes"
fi
# Inspect selected archive members only. Preserve the original one-pass
# link for programs without initialized state, including their exact ELF.
flags=(--build-id=none --fatal-warnings --no-undefined --orphan-handling=error "@$work/heap.ldflags"
       -nostdlib -static -z max-page-size=0x1000 -T "$root/code/kit/vessel-debug.ld"
       "$work/entry.o" "$work/ny.o" "${objects[@]}" "$work/libvessel.a" "$runtime")
# Version the binding's verified ABS symbol without moving either LOAD.
# A loader that knows only version 1 must reject these executables.
if [[ $version == 2 ]]; then
    flags+=("--defsym=anomalous_ny_vessel_${profile}=2")
fi
if (( ${#heap[@]} )) && grep -Eq '^(__wrap_anomalous_main|__dimension_heap_usage)$' "$work/defined"; then
    fail 'application defines a reserved heap measurement function'
fi
if (( ${#arena[@]} )) && grep -Eq '^(__wrap_anomalous_main|nyrt_heap_used)$' "$work/defined"; then
    fail 'application defines a reserved arena measurement function'
fi
# Only the entry adapter may opt into a structured snapshot. Keep raw
# input byte-for-byte transparent for all previously linked programs.
if (( ${#startup[@]} )); then
    if grep -Eq '^(__dimension_(startup|snapshot|file)|anomalous_file_input)$' "$work/defined"; then
        fail 'application defines a reserved startup function'
    fi
    flags+=(--defsym=__dimension_startup_v1=1)
fi
if (( ${#writable[@]} )); then
    if grep -Eq '^(__dimension_(grant|writeback|store|output)|__wrap_anomalous_main)$' "$work/defined"; then
        fail 'application defines a reserved writable file function'
    fi
    if [[ ${writable[0]} == --writable-64k ]]; then
        flags+=(--defsym=__dimension_writable_v2=1)
    else
        flags+=(--defsym=__dimension_writable_v1=1)
    fi
fi
if awk '$1 ~ /^[.]l?data([.]|$)/ && $2 > 0 { found = 1 } END { exit !found }' "$work/sizes"; then
    if grep -Eq '^(__dimension_data_(begin|end|image)|__(real|wrap)___ny_entry)$' "$work/defined"; then
        fail 'application defines a reserved data startup symbol'
    fi
    if grep -Eq '^[.]l?data[.]rel[.]ro([.]|[[:space:]])' "$work/sizes"; then
        fail 'read-only after relocation sections are unsupported'
    fi
    python3 -B "$root/code/kit/vessel_data.py" "$binding" "$work" "${flags[@]}"
else
    ld -T "$binding" -o "$work/vessel.elf" "${flags[@]}"
fi
# Only the assembly binding may select a non-default layout. Check the
# completed link as well, including definitions from selected archives.
nm -P -g --defined-only "$work/vessel.elf" > "$work/linked.nm"
if [[ $binding == "$work/constructors.ld" ]]; then
    python3 -B "$root/code/kit/vessel_data.py" --check-init-array "$work"
fi
if (( ${#rtti[@]} )); then
    python3 -B "$root/code/kit/vessel_data.py" --check-rtti "$work/vessel.elf"
fi
for marker in large expanded; do
    if [[ $profile == "$marker" ]]; then
        grep -Eq "^anomalous_ny_vessel_${marker} A $version( |$)" "$work/linked.nm" ||
            fail "incorrect $marker layout marker"
    elif grep -q "^anomalous_ny_vessel_$marker " "$work/linked.nm"; then
        fail "unexpected $marker layout marker in $profile link"
    fi
done
# Console admission checks an exact section table. Keep the fully
# linked DWARF on the host and publish the guest ELF last.
guest=$work/vessel.elf
readelf -SW "$work/vessel.elf" > "$work/sections"
if grep -Eq '[[:space:]][.]debug_' "$work/sections"; then
    companion=$output.debug
    [[ ! -L $companion && ( ! -e $companion || -f $companion ) ]] || fail "expected a regular file: $companion"
    guest=$work/guest.elf
    objcopy --remove-section='.debug_*' "$work/vessel.elf" "$guest"
fi
# Non-compact programs require serial delivery. Even when both LOADs
# fit, symbols and padding can put the complete file over its limit.
if [[ $profile != compact ]]; then
    limit=65536
    if [[ $profile == expanded ]]; then limit=262144; fi
    bytes=$(stat -c %s "$guest")
    (( bytes <= limit )) || fail "$profile ELF is $bytes bytes, exceeding the $limit-byte loader limit"
fi
if [[ $guest != "$work/vessel.elf" ]]; then
    mv -fT -- "$work/vessel.elf" "$companion"
fi
mv -fT -- "$guest" "$output"
