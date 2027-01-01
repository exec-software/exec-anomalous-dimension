#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
usage() {
    echo 'usage: darwin.sh [--guest | --dynamic-guest | --startup-guest | --discovery-guest | --main | --main-guest | --writes | --writes-guest | --process | --process-guest]' >&2
    exit 2
}
(( $# <= 1 )) || usage
profile=all
if [[ ${1:-} == --main || ${1:-} == --writes || ${1:-} == --process ]]; then
    profile=${1#--}
elif (( $# )); then
    case $1 in
        --guest) profile=c; record=reach.nildata; previous= ;;
        --dynamic-guest) profile=dynamic; record=dynamic-reach.nildata; previous=c ;;
        --startup-guest) profile=startup; record=startup-reach.nildata; previous=dynamic ;;
        --discovery-guest) profile=discovery; record=startup-reach.nildata ;;
        --main-guest) profile=main; record=main-reach.nildata ;;
        --writes-guest) profile=writes; record=writes-reach.nildata ;;
        --process-guest) profile=process; record=process-reach.nildata ;;
        *) usage ;;
    esac
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a trusted Anomalous checkout with the pinned guest SDK}"
    : "${ANOMALOUS_DARWIN_NILASSEMBLER:?set ANOMALOUS_DARWIN_NILASSEMBLER to the export-capable Mach-O assembler}"
    host=$(cd -- "$ANOMALOUS_ROOT" && pwd -P)
    ANOMALOUS_DARWIN_NILASSEMBLER=$(realpath -e -- "$ANOMALOUS_DARWIN_NILASSEMBLER")
    LLVM_BIN=$(cd -- "${LLVM_BIN:-/usr/lib/llvm-18/bin}" && pwd -P)
    export ANOMALOUS_DARWIN_NILASSEMBLER LLVM_BIN
    : "${CLANG:=$LLVM_BIN/clang}"
    : "${LLVM_NM:=$LLVM_BIN/llvm-nm}"
fi
cd "$(dirname "$0")/../.."
export LC_ALL=C
mkdir -p build
work=$(mktemp -d build/darwin.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT

compiler=${CLANG:-clang}
reader=${LLVM_NM:-$("$compiler" -print-prog-name=llvm-nm)}
flags=(-std=c11 -ffreestanding -nostdinc -fno-stack-protector -mno-red-zone -Os -fno-omit-frame-pointer
       -fno-unwind-tables -fno-asynchronous-unwind-tables -Wall -Wextra -Werror
       -pedantic-errors -Icode -c)
compile_client() {
    local source=$1 name=$2 entry=$3
    shift 3
    "$compiler" -target x86_64-apple-macos11 "${flags[@]}" "$source" -o "$work/$name.o"
    "$reader" --undefined-only --just-symbol-name "$work/$name.o" | sort > "$work/$name.imports"
    printf '%s\n' "$@" | diff -u - "$work/$name.imports"
    "$reader" --defined-only --extern-only --just-symbol-name "$work/$name.o" > "$work/exports"
    printf '%s\n' "$entry" | diff -u - "$work/exports"
}

check_pin() {
    local key=$1 file=$2 pins=${3:-$work/reach.json} expected
    expected=$(jq -er --arg key "$key" '.evidence[$key] | select(test("^[0-9a-f]{64}$"))' "$pins")
    printf '%s  %s\n' "$expected" "$file" | sha256sum --check -
}

# An unrelated command failure cannot count as a rejected transcript.
expect_rejection() {
    local diagnostic=$1 output
    shift
    if output=$(./djinn run -- "$@" 2>&1) || ! grep -Fq "$diagnostic" <<<"$output"; then
        printf 'Expected %s to reject with "%s"\n%s\n' "$*" "$diagnostic" "$output" >&2
        exit 1
    fi
}

# Pair the two runs by digest and compare all three placements. The kit
# knows the requested memory sizes and dependency counts, not the addresses.
check_runs() {
    local route=$1 pins=$2 direct=$3 stdout=$4
    jq -se --slurpfile pins "$pins" --argjson direct "$direct" --arg stdout "$stdout" '
        def events($suffix):
            map(select(.event == ("kernel.darwin_application_test." + $suffix)));
        events("discovered") as $runs |
        ($stdout | split(" ")) as $chunks |
        ($runs | map(.seed)) == [96, 320] and
        ($runs | all(.sha256 == $pins[0].evidence.image_sha256 and
            .direct == $direct and .imports == $direct + 1 and
            .client_base != "0x100000000" and
            ([.client_base, .library_base, .reply_base] | unique | length == 3))) and
        ($runs | map(.client_base) | unique | length == 2) and
        ($runs | map(.library_base) | unique | length == 2) and
        ($runs | map(.reply_base) | unique | length == 2) and
        (events("write") | map(.stdout_hex)) == ($chunks + $chunks)
    ' "$host/build/qemu_darwin_discovery_${route}_"{96M,320M}.log >/dev/null
}

# The C object imports only write. The runtime adds _exit when linking
# the entry that translates main's ordinary return into the exit status.
check_main_guest() {
    local out="$PWD/$work/linked" image
    local single=48656c6c6f2c2044617277696e210a split='48656c6c6f2c20 44617277696e 210a'
    local full="$PWD/code/tests/darwin_process.txt" short="$PWD/code/tests/darwin_process_short.txt"
    image="$out/consumer.macho"
    check_pin header_sha256 code/interop/darwin/open.h
    check_pin source_sha256 "code/tests/darwin_$profile.c"
    check_pin object_sha256 "$work/$profile.o"
    make -C "$host/grimoire/darwin" link-main CLIENT_OBJECT="$PWD/$work/$profile.o" OUT="$out" \
        NILCOMPILER="$host/runtime/nilcompiler" NILASSEMBLER="$ANOMALOUS_DARWIN_NILASSEMBLER"
    check_pin image_sha256 "$image"
    check_pin library_sha256 "$out/libanomalous_darwin.dylib"
    check_pin reply_sha256 "$out/libanomalous_reply.dylib"
    "$reader" --undefined-only --just-symbol-name "$image" | sort > "$work/image-imports"
    printf '%s\n' __exit _write | diff -u - "$work/image-imports"
    case $profile in
        process)
            check_pin full_sha256 "$full"
            check_pin short_sha256 "$short"
            # A same-length change must also fail replay, even with
            # the right number of arguments and environment entries.
            sed 's/NAME=Darwin/NAME=darwin/' "$full" > "$out/changed.txt"
            check_main_run "$image" "$split" full "$full" "$short" "$out/changed.txt"
            check_main_run "$image" "$single" short "$short" "$full"
            echo 'Darwin main checked both launch files and chose three writes or one at 96 and 320 MiB.'
            ;;
        writes)
            jq -e '.write_counts == [7, 6, 2]' "$work/reach.json" >/dev/null
            check_main_run "$image" "$split"
            echo 'Darwin main wrote 7, 6 and 2 bytes in order and returned zero at 96 and 320 MiB.'
            ;;
        main)
            check_main_run "$image" "$single"
            echo 'Darwin main wrote 15 bytes and returned zero at 96 and 320 MiB.'
            ;;
    esac
}

check_main_run() {
    local image=$1 chunks=$2 name=${3:-} input=${4:-} size log other
    local -a buffers
    local pins="$PWD/$work/reach.json"
    (
        cd "$host"
        if [[ -n $input ]]; then
            ./djinn run -- darwin-process-run "$image" "$input"
        else
            ./djinn run -- darwin-discovery-run "$image"
        fi
        for size in 96M 320M; do
            log="build/qemu_darwin_discovery_external_${size}.log"
            # Building the discovery disk also links the two-import client.
            if [[ -n $input ]]; then
                ./djinn run -- verify-darwin-process-log "$image" "$input" "$log"
                for other in "${@:5}"; do
                    expect_rejection 'Darwin process input mismatch' \
                        verify-darwin-process-log "$image" "$other" "$log"
                done
                expect_rejection 'unexpected Darwin process evidence' verify-darwin-discovery-log "$image" "$log"
                expect_rejection 'Darwin discovery client digest mismatch' \
                    verify-darwin-process-log build/darwin-discovery/consumer.macho "$input" "$log"
                jq -se --slurpfile pins "$pins" --arg name "$name" \
                    --argjson bytes "$(wc -c < "$input")" --arg chunks "$chunks" '
                    $pins[0] as $record |
                    (map(select(.event == "kernel.darwin_application_test.process") |
                         [.argc, .envc, .bytes, .sha256])) ==
                        [[$record[$name].argc, $record[$name].envc, $bytes, $record.evidence[$name + "_sha256"]]] and
                    ($chunks | split(" ") | map(length / 2)) == $record[$name].write_counts
                ' "$log" >/dev/null
            else
                ./djinn run -- verify-darwin-discovery-log "$image" "$log"
                expect_rejection 'Darwin discovery client digest mismatch' \
                    verify-darwin-discovery-log build/darwin-discovery/consumer.macho "$log"
                expect_rejection 'extra or oversized Darwin record' verify-darwin-startup-log "$log"
            fi
            jq -se --arg chunks "$chunks" '
                def events($suffix):
                    map(select(.event == ("kernel.darwin_application_test." + $suffix)));
                ($chunks | split(" ")) as $parts |
                ($parts | map(length / 2)) as $counts |
                ($parts | length) as $writes |
                events("returned") as $returns |
                (events("refused") == []) and
                (map(.event | split(".")[-1] | select(. == "held" or . == "write")) ==
                    [$parts[] | "held", "write"]) and
                (events("held") | map([.fd, .count, .bytes_verified])) == ($counts | map([1, ., .])) and
                (events("write") | map([.value, .secondary, .carry])) == ($counts | map([., 0, 0])) and
                (events("write") | map(.stdout_hex)) == $parts and
                ($returns | map(.status)) == [0] and
                ([$returns[0].main_return, $returns[0].exit_return] |
                    all(test("^0x[1-9a-f][0-9a-f]*$")) and (unique | length == 2)) and
                (events("exit") | map(.status)) == [0] and
                (events("runtime") | map([.caller, .errno_before, .errno_after_success, has("errno_after_error")])) ==
                    [["c11-main", 0, 0, false]] and
                (events("passed") | map([.traps, .replies, .exits, .resources_restored])) ==
                    [[($writes + 1), $writes, 1, 1]]
            ' "$log" >/dev/null
            if [[ $chunks == *" "* ]]; then
                # Check the observed addresses without assuming either slide.
                mapfile -t buffers < <(jq -r 'select(.event == "kernel.darwin_application_test.held") | .buffer' "$log")
                [[ ${#buffers[@]} == 3 && ${buffers[0]} =~ ^0x[1-9a-f][0-9a-f]{0,11}$ ]]
                [[ ${buffers[1]} == "$(printf '0x%x' "$((buffers[0] + 7))")" ]]
                [[ ${buffers[2]} == "$(printf '0x%x' "$((buffers[0] + 13))")" ]]
            fi
        done
    )
    check_runs external "$work/reach.json" 1 "$chunks"
}

if [[ $profile == all || $profile == main ]]; then
    compile_client code/tests/darwin_main.c main _main _write
    echo 'The Darwin C11 main object exports _main and imports only _write.'
    [[ ${1:-} != --main ]] || exit 0
fi
if [[ $profile == all || $profile == writes ]]; then
    compile_client code/tests/darwin_writes.c writes _main _write
    echo 'The Darwin C11 three-write object exports _main and imports only _write.'
    [[ ${1:-} != --writes ]] || exit 0
fi
if [[ $profile == all || $profile == process ]]; then
    compile_client code/tests/darwin_process.c process _main _write
    echo 'The Darwin C11 argument and environment object exports _main and imports only _write.'
    [[ ${1:-} != --process ]] || exit 0
fi
if [[ $profile != main && $profile != writes && $profile != process ]]; then
    compile_client code/tests/darwin.c client _darwin_consumer ___error __exit _write
    if [[ $profile == all || $profile == discovery ]]; then
        compile_client code/tests/darwin_discovery.c indirect _darwin_consumer __exit _write
        echo 'The second Darwin client imports only __exit and _write.'
    fi

    for target in x86_64-unknown-linux-gnu arm64-apple-macos11; do
        if "$compiler" -target "$target" "${flags[@]}" code/tests/darwin.c -o "$work/wrong.o" 2>"$work/rejection"; then
            echo "unexpected Darwin header acceptance for $target" >&2
            exit 1
        fi
        grep -Fq 'Anomalous Darwin interop requires the x86-64 Darwin LP64 target' "$work/rejection"
    done
    echo 'Darwin C11 consumer imports exactly ___error, __exit and _write.'

    if [[ -n ${DARWIN_CALLER:-} ]]; then
        "$reader" --undefined-only --just-symbol-name "$DARWIN_CALLER" | sort > "$work/guest"
        diff -u "$work/guest" "$work/client.imports"
        echo 'C and guest assembly callers request the same symbols.'
    fi
fi

[[ $profile != all ]] || exit 0
export ANOMALOUS_DARWIN_DIMENSION="$PWD"
"$host/runtime/nilcompiler" --to-json "code/interop/darwin/$record" > "$work/reach.json"
if [[ $profile == main || $profile == writes || $profile == process ]]; then
    check_main_guest
    exit 0
fi

# Only the OS builds the disk and judges a boot. Independently compile our
# public consumer and require the exact object that the OS used to link it.
check_pin header_sha256 code/interop/darwin/open.h
check_pin source_sha256 code/tests/darwin.c
check_pin object_sha256 "$work/client.o"
if [[ $profile == discovery ]]; then
    "$host/runtime/nilcompiler" --to-json code/interop/darwin/discovery-reach.nildata > "$work/indirect.json"
    check_pin header_sha256 code/interop/darwin/open.h "$work/indirect.json"
    check_pin source_sha256 code/tests/darwin_discovery.c "$work/indirect.json"
    check_pin object_sha256 "$work/indirect.o" "$work/indirect.json"
fi
(
    cd "$host"
    ./djinn run -- "darwin-${profile}-smoke"
    if [[ $profile == discovery ]]; then
        for route in direct transitive; do
            image=build/darwin-startup/consumer.macho
            other=build/darwin-discovery/consumer.macho
            if [[ $route == transitive ]]; then
                image=build/darwin-discovery/consumer.macho
                other=build/darwin-startup/consumer.macho
            fi
            for size in 96M 320M; do
                log="build/qemu_darwin_discovery_${route}_${size}.log"
                ./djinn run -- verify-darwin-discovery-log "$image" "$log"
                expect_rejection 'Darwin discovery client digest mismatch' \
                    verify-darwin-discovery-log "$other" "$log"
                expect_rejection 'extra or oversized Darwin record' verify-darwin-startup-log "$log"
            done
        done
        exit 0
    fi
    for size in 96M 320M; do
        log="build/qemu_darwin_${profile}_${size}.log"
        ./djinn run -- "verify-darwin-${profile}-log" "$log"
        if [[ -n $previous ]]; then
            expect_rejection 'extra or oversized Darwin record' "verify-darwin-${previous}-log" "$log"
        fi
    done
)
artifacts="$host/build/darwin-$profile"
if [[ $profile == discovery ]]; then
    # The direct client and both libraries are the original startup files.
    artifacts="$host/build/darwin-startup"
fi
cmp "$work/client.o" "$artifacts/consumer.o"
if [[ $profile == c ]]; then
    check_pin image_sha256 "$artifacts/fixture.macho"
    echo 'The kit consumer matched the booted Darwin C fixture at 96 and 320 MiB.'
    exit 0
fi

image="$artifacts/consumer.macho"
library="$artifacts/libanomalous_darwin.dylib"
check_pin image_sha256 "$image"
check_pin library_sha256 "$library"
"$reader" --undefined-only --just-symbol-name "$image" | sort > "$work/image-imports"
diff -u "$work/client.imports" "$work/image-imports"
"$reader" --defined-only --extern-only --just-symbol-name "$library" | sort > "$work/library-exports"
"$reader" --undefined-only --just-symbol-name "$library" > "$work/library-imports"
if [[ $profile == dynamic ]]; then
    diff -u "$work/client.imports" "$work/library-exports"
    test ! -s "$work/library-imports"
    echo 'The kit consumer matched the dynamically bound Darwin executable and library at 96 and 320 MiB.'
    exit 0
fi

reply="$artifacts/libanomalous_reply.dylib"
check_pin reply_sha256 "$reply"
result=_anomalous_darwin_system__exec_anomalous_darwin_write_result
printf '%s\n' __exit _write | diff -u - "$work/library-exports"
printf '%s\n' "$result" | diff -u - "$work/library-imports"
"$reader" --defined-only --extern-only --just-symbol-name "$reply" | sort > "$work/reply-exports"
printf '%s\n' ___error "$result" | diff -u - "$work/reply-exports"
"$reader" --undefined-only --just-symbol-name "$reply" > "$work/reply-imports"
test ! -s "$work/reply-imports"

# Inspect the actual chains, including the provider of every import, and
# the single initializer offset in each library. LLVM lists the install
# name of a dylib first, then its dependencies in ordinal order.
inspect_file() {
    local file=$1
    echo "${file##*/}"
    "$LLVM_BIN/llvm-objdump" --macho --dyld-info --chained-fixups --dylibs-used --section-headers "$file" |
        awk '$2 == "__init_offsets" { print "initializer", $3 }
             $5 == "bind" { print "bind", $1, $2, $7, $8 }
             $5 == "rebase" { print "rebase", $1, $2 }
             $1 == "pointer_format" { print "pointer", $4 }
             $2 == "(compatibility" { print "install", $1 }'
}
for file in "$image" "$library" "$reply"; do
    inspect_file "$file"
done > "$work/startup"
diff -u - "$work/startup" <<EXPECTED
consumer.macho
bind __DATA_CONST __got libanomalous_darwin __exit
bind __DATA_CONST __got libanomalous_reply ___error
bind __DATA_CONST __got libanomalous_darwin _write
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_darwin.dylib
install @rpath/libanomalous_reply.dylib
libanomalous_darwin.dylib
initializer 00000004
bind __DATA_CONST __got libanomalous_reply $result
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_darwin.dylib
install @rpath/libanomalous_reply.dylib
libanomalous_reply.dylib
initializer 00000004
rebase __DATA_CONST __const
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_reply.dylib
EXPECTED
if [[ $profile == startup ]]; then
    echo 'The kit consumer matched both Darwin libraries and the startup run at 96 and 320 MiB.'
    exit 0
fi

indirect="$host/build/darwin-discovery"
cmp "$work/indirect.o" "$indirect/consumer.o"
check_pin image_sha256 "$indirect/consumer.macho" "$work/indirect.json"
check_pin library_sha256 "$indirect/libanomalous_darwin.dylib" "$work/indirect.json"
check_pin reply_sha256 "$indirect/libanomalous_reply.dylib" "$work/indirect.json"
cmp "$library" "$indirect/libanomalous_darwin.dylib"
cmp "$reply" "$indirect/libanomalous_reply.dylib"
"$reader" --undefined-only --just-symbol-name "$indirect/consumer.macho" | sort > "$work/image-imports"
diff -u "$work/indirect.imports" "$work/image-imports"
inspect_file "$indirect/consumer.macho" > "$work/transitive"
diff -u - "$work/transitive" <<'EXPECTED'
consumer.macho
bind __DATA_CONST __got libanomalous_darwin __exit
bind __DATA_CONST __got libanomalous_darwin _write
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_darwin.dylib
EXPECTED

# Both programs arrive after the disk build. The catalog carries only
# the shared libraries. Check entire files, including their link edits.
python3 - "$host/build/darwin-discovery-test.img" "$image" "$indirect/consumer.macho" "$library" "$reply" <<'PYTHON'
import sys
from pathlib import Path

disk = Path(sys.argv[1]).read_bytes()
for path, expected in zip(sys.argv[2:], (0, 0, 1, 1)):
    if disk.count(Path(path).read_bytes()) != expected:
        sys.exit(f"Expected {expected} complete copies of {path} on the discovery disk")
PYTHON

check_runs direct "$work/reach.json" 2 616e6f6d616c6f75730a
check_runs transitive "$work/indirect.json" 1 72656c6f63617465640a
echo 'One Darwin disk matched both external clients at both placements.'
