#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Package the working sources, including new dimensions before they are staged.
set -euo pipefail
export LC_ALL=C
umask 022
cd "$(dirname "$0")/../.."

fail() { printf 'package: %s\n' "$*" >&2; exit 1; }
root=$(git rev-parse --show-toplevel)
[[ "$root" == "$(pwd -P)" ]] || fail "run in a kit checkout"
[[ -f VERSION && ! -L VERSION ]] || fail "expected a regular VERSION"
version=$(<VERSION)
[[ "$version" =~ ^v[1-9][0-9]*(-rc\.[1-9][0-9]*)?$ ]] || fail "invalid VERSION"
name="exec-anomalous-dimension-$version"
[[ ! -L build ]] || fail "build must not be a symlink"
mkdir -p build
stage=$(mktemp -d build/package.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT

# The installed SDK, local configuration and runtime checkouts are never
# release inputs. Only shipped Execute sources come from the index.
{
    printf '%s\0' .editorconfig .gitattributes .gitignore VERSION dimension makefile \
        setup.sh readme.md seed.md notice.md security.md contributing.md contributors.md license
    git ls-files -z -- licenses .execute/files .execute/libraries .execute/library/readme.md \
        .execute/pages .execute/pages.nilmarkup .execute/toolchain/execute \
        .execute/toolchain/execute-project-graph
    printf '%s\0' docs/adr/{0001-verify-dimension-reach,0002-application-packages,0003-vessel-links,0004-hosted-settings,0005-hosted-approval,0006-application-properties,0007-hosted-wiring,0008-atoma-default-agent,0009-application-inventory,0010-explicit-web-navigation,0011-hosted-html-consumers,0012-desk-removal-and-free-placement,0013-cleanup-approval,0014-djinn-source-package,0015-nil-source-units,0016-reactor-placement,0017-covenant-approval,0018-desk-reordering,0019-optional-website-profiles,0020-lambda-catalogue-imports,0021-vessel-storage-reuse,0022-c-entry-and-console,0023-hag-info-vessel,0024-console-vessel,0025-clang-vessel-builds,0026-vessel-standard-library,0027-post-boot-console,0028-integer-conversions,0029-launch-input,0030-integer-ranges,0031-descriptor-output,0032-cmake-vessel-builds,0033-explicit-archive-search,0034-host-debug-companions,0035-standard-streams,0036-hag-driver-registry,0037-gnu-make-driver,0038-large-console-layout,0039-gnu-string-view,0040-sort-and-search,0041-gnu-vector,0042-gnu-project-headers,0043-program-termination,0044-hag-standalone-allocator,0045-initialized-state,0046-integer-atomics,0047-assertions,0048-cpython-table,0049-cpython-objects,0050-network-observations,0051-darwin-c-interop,0052-darwin-c-guest,0053-darwin-dynamic-guest,0054-darwin-startup-guest,0055-darwin-discovery-guest,0056-expanded-console,0057-mixed-language-features,0058-darwin-main-guest,0059-darwin-writes-guest}.md \
        docs/{integrations,djinn,roadmap}.md scripts/djinn.sh djinn.anomalous-dimension.nildata code/readme.md \
        code/kit/{catalog,cli.ny,manifest.ny,reactor.ny,palette.ny,inventory.ny,entry.ny,main.c,anomalous.cmake,cc-make.sh,vessel-profile.sh,vessel-debug.ld,vessel-link.sh,vessel-data.S,vessel_data.py,vessel_run.py,vessel_loader.py,vessel-library.sh,nilbuild.sh} code/bridges/{lambda,placement}.ny \
        code/tests/{inventory.ny,inventory.sh,fission_inventory.sh,program_inventory.ny,program_inventory.nildata,program_inventory.sh} code/examples/fission_inventory.ny \
        code/tests/uniscreen.{ny,py,sh} code/tests/{reactor.ny,reactor.sh,oculus_reactor.ny,oculus_reactor.sh,photon_placement.ny,photon_placement.sh,fission_placement.ny,fission_placement.sh} \
        code/tests/{wiring.ny,wiring.sh,oculus_wire.ny,oculus_wire.sh} code/examples/monitor_wire.ny \
        code/tests/{cleanup.ny,cleanup.nildata,cleanup.sh} code/tests/covenant.{ny,matrix,nildata,sh} \
        docs/adr/0095-card-settings.md code/examples/card-settings.{matrix,nildata} code/tests/card_settings.ny \
        docs/adr/0097-permissions-hub.md code/anomalous.permissions/tests/{contract.sh,permissions.ny,permissions.matrix} code/examples/permissions.ny \
        code/tests/{properties.ny,properties.sh,property_host.py} code/examples/property_host.ny \
        code/tests/{admission.ny,admission.matrix,session.ny,admission.sh,fission.sh,fission_live.ny,fission_live.py,a2e.ny,a2e.py} \
        code/examples/{fission.ny,studio.matrix,studio.nildata,tools.nildata,tools.ny,settings.matrix,workbench.ny,nil.project.nildata} \
        code/tests/{application.ny,applications.sh,settings.ny,persistence.ny,persistence.sh,portable_settings.ny,portable_settings.sh,workbench.sh,lambda.ny,lambda.sh} \
        code/kit/freestanding/{assert.c,assert.h,string.c,string.h,cstring,ctype.h,ctype.c,stdio.c,stdio.h,file_internal.h,sys/types.h,unistd.h,write.c,file.c,input.c,startup.c,alloc.c,stdlib.h,exit.c,errno.h,integer.c,sort.c,new.cpp,terminate.cpp,stdbit.h} \
        code/kit/cxx/{cassert,new,cstdlib,cerrno,cstddef,cstdint,cstdio,cctype,charconv,system_error} code/kit/libstdcxx/{bits/os_defines.h,bits/c++config.h,vector,charconv,system_error,cstdio,cstdlib,new,headers.sh} \
        docs/adr/0085-workbench-strip.md \
        docs/adr/0078-reactor-tree.md \
        docs/adr/0077-reactor-toolbox.md \
        docs/adr/0076-incomplete-type-identity.md \
        docs/adr/0075-stack-usage.md code/kit/vessel-stack.S code/tests/cc-stack-usage.sh code/tests/stack-usage/probe.cpp \
        docs/adr/0080-writable-streams.md code/kit/freestanding/writable.c \
        code/tests/cc-{writable,stdout-file}.sh code/tests/writable/{main.c,scratch.cpp,stdout.c} \
        docs/adr/0079-arena-search.md code/tests/cc-arena.sh code/tests/arena.c \
        docs/adr/0091-heap-usage.md code/tests/cc-heap-{model,usage}.sh code/tests/heap-model.c \
        code/tests/heap-usage/{resize.c,lifetime.cpp} \
        docs/adr/0089-compact-headers.md code/tests/cc-compact-headers.sh \
        docs/adr/0088-zpipe.md code/tests/cc-zpipe.sh code/tests/zpipe/{SHA256SUMS,replay.py} \
        docs/adr/0087-offline-binding.md \
        docs/adr/0086-console-result.md code/tests/cc-result.sh code/tests/writable/result.c \
        docs/adr/0090-file-descriptors.md code/kit/freestanding/fcntl.h code/tests/cc-descriptors.sh \
        code/tests/descriptors/{main.c,append.cpp,input.c} \
        docs/adr/0084-arena-usage.md code/tests/cc-arena-usage.sh code/tests/arena-usage/{holes,termination}.c \
        docs/adr/0083-a2e-pattern.md code/tests/cc-a2e-pattern.sh code/tests/pattern/replay.py \
        docs/adr/0082-gnu-deque.md code/kit/libstdcxx/deque code/tests/cc-deque.sh code/tests/collections/deque.cpp \
        docs/adr/0081-console-streams.md code/kit/{cxx,libstdcxx}/{iosfwd,ostream,iostream} \
        code/tests/cc-{ostream,nil-contracts}.sh code/tests/ostream/{main.cpp,helper.cpp,windows-return.patch} \
        docs/adr/0074-checked-errors.md code/kit/{cxx/stdexcept,libstdcxx/stdexcept,libstdcxx/bits/functexcept.h,freestanding/stdexcept.cpp} \
        code/tests/cc-checked.sh code/tests/checked/{requests.hpp,main.cpp,library.cpp} \
        docs/adr/0073-cxx-exceptions.md code/tests/cc-exceptions{,-link}.sh code/tests/exceptions/{bridge.c,library.cpp,main.cpp,probe.h} \
        code/kit/{vessel-unwind.sh,freestanding/exceptions.cpp,unwind/{__thread/support.h,include/atomic_support.h,inttypes.h}} \
        code/kit/llvm/libcxxabi/src/{cxa_exception.cpp,cxa_exception.h,cxa_exception_storage.cpp,cxa_personality.cpp,cxa_handlers.h,fallback_malloc.h,stdlib_exception.cpp} \
        code/kit/llvm/libunwind/include/{__libunwind_config.h,libunwind.h,mach-o/compact_unwind_encoding.h,unwind.h,unwind_itanium.h} \
        code/kit/llvm/libunwind/src/{AddressSpace.hpp,CompactUnwinder.hpp,DwarfInstructions.hpp,DwarfParser.hpp,EHHeaderParser.hpp,RWMutex.hpp,Registers.hpp,Unwind-EHABI.h,UnwindCursor.hpp} \
        code/kit/llvm/libunwind/src/{UnwindLevel1.c,UnwindRegistersRestore.S,UnwindRegistersSave.S,assembly.h,config.h,dwarf2.h,libunwind.cpp,libunwind_ext.h,shadow_stack_unwind.h} \
        docs/adr/0072-cxx-rtti.md code/kit/{rtti.h,cxx/exception,cxx/typeinfo,libstdcxx/typeinfo,freestanding/rtti.cpp} \
        code/kit/llvm/SHA256SUMS code/kit/llvm/libcxxabi/{include/{cxxabi.h,__cxxabi_config.h},src/{private_typeinfo.cpp,private_typeinfo.h,stdlib_typeinfo.cpp,abort_message.h}} \
        code/tests/cc-rtti.sh code/tests/rtti/{types.hpp,main.cpp,library.cpp} \
        docs/adr/0070-cpython-numeric-abi.md code/tests/cc-python-numeric.sh code/tests/python-table/{numeric.h,numeric.c,measure.c} \
        docs/adr/0069-nonlocal-jumps.md code/kit/freestanding/setjmp.{h,S} code/kit/{cxx,libstdcxx}/csetjmp \
        code/tests/{cc-setjmp,hag-slab}.sh code/tests/setjmp/{main.c,nested.cpp,registers.S} code/tests/hag/slab/main.c \
        docs/adr/0068-floating-input.md code/kit/freestanding/float_parse.c code/examples/statistics.cpp \
        code/tests/{cc-fp-parse,cc-statistics}.sh code/tests/fp-parse/{compare.c,report.c,reader.cpp} \
        docs/adr/{0066-scalar-math,0067-floating-format}.md code/kit/{cxx,libstdcxx}/cmath \
        code/kit/freestanding/{math.c,math.h,float_format.h} code/tests/{cc-math,cc-fp-format}.sh \
        code/tests/math/{classify.c,oracle.c,main.cpp} code/tests/fp-format/{compare,report}.c \
        docs/adr/0065-x87-sse2.md code/kit/x87-sse2.h code/tests/{cc-fp-link,cc-fp-state,cc-binary32}.sh \
        code/tests/fp/{state.c,calculate.cpp} code/tests/binary32/{casts.c,main.cpp} \
        docs/adr/0064-hag-memory.md code/tests/hag-usage.sh code/tests/hag/words/usage.cpp \
        docs/adr/0063-cxx-lifetimes.md code/tests/cc-lifetimes.sh \
        code/tests/lifetimes/{main.cpp,library.cpp,handlers.c,local.cpp} \
        docs/adr/0062-utc-calendar.md code/kit/freestanding/{calendar.c,strftime.c,time.c,time.h} \
        code/kit/{cxx,libstdcxx}/ctime code/examples/utc.cpp code/tests/{cc-calendar,cc-time}.sh \
        code/tests/time/{calendar,sample}.c \
        docs/adr/0061-gnu-strings.md code/kit/libstdcxx/{bits/dimension_allocator.h,string} \
        code/tests/{cc-string.sh,string.cpp,string-failure.cpp,cc-bindings.sh,bindings.cpp} \
        docs/adr/0060-console-startup.md \
        code/tests/python-table/{Python.h,probe.c,objects.c} code/tests/startup/{parser.c,delta.c,main.cpp} code/tests/expanded/histogram.c code/tests/data/{state.c,main.cpp} code/tests/exit/{contexts.c,handlers.c,destructors.cpp} \
        code/tests/{alloc.c,alloc.cpp,view-bounds.cpp,vector.cpp,vector-failure.cpp,sort.c,sort.cpp,sort-reference.c,large.c,integer.c,integer.cpp,integer-reference.c,file.c,file.cpp,streams.c,streams.cpp,ctype.c,ctype.cpp,charconv.cpp,charconv-reference.cpp,strings.c,strings.cpp,stdio.c,write.c,console.c,stdbit.c,exhaust.cpp} \
        code/examples/count/{CMakeLists.txt,Makefile,counter.c,counter.h,main.cpp} \
        code/examples/{document.matrix,hello.c,hello.matrix,reflect.ny,vessel.cpp,samples.cpp,log-summary.cpp,percentiles.cpp,rank.c,storage.c,readings.c,lines.c,inspect.cpp,total.cpp,compare.c,compare.cpp} \
        code/tests/hag/registry/{CMakeLists.txt,main.cpp,include/hag/core/instance.h} \
        code/tests/hag/{words/CMakeLists.txt,words/main.cpp,allocator/CMakeLists.txt,allocator/main.c,info/CMakeLists.txt} \
        code/tests/hag/{standalone/alignment.patch,boot.sh,linux.S,platform.c,snapshot.c,capture.py,verify.py,vessel.patch} code/tests/{hag,hag-snapshot,hag-allocator,hag-standalone,hag-registry,hag-words}.sh \
        code/tests/console/{limits.c,transcript.py,loader.py,startup.py,input_rejections.py} code/tests/{backend,bootstrap,c,cc,cc-console,cc-loader,cc-integer,cc-charconv,cc-file,cc-exit,cc-exit-headers,cc-exit-guest,cc-data,cc-data-guest,cc-assert,cc-python-table,cc-streams,cc-streams-guest,cc-input,cc-startup,cc-ndk,cc-make,cc-large,cc-expanded,cc-expanded-limits,cc-standards,cc-string-view,cc-vector,cc-gnu-projects,cc-sort,cc-sort-guest,cc-debug,cc-library-search,cc-cmake,cc-cmake-guest,cc_vessel,kit,languages,package,vessel,distribution}.sh code/tests/{interop.c,manifest.ny} \
        docs/adr/0093-hosted-editor-documents.md code/kit/editor.sh code/tests/editor.sh code/anomalous.editor/tests/editor.ny code/examples/editor.matrix \
        code/tests/backend/document.ny code/tests/languages/{rite,warrant}.{matrix,ny} \
        docs/adr/0094-hardware-observations.md code/examples/hardware.nildata code/anomalous.hardware/tests/{hardware.ny,hardware.matrix,installed.ny,hardware.jsonl,contract.sh} \
        code/examples/network.nildata code/anomalous.network/tests/{network.ny,network.matrix,network.jsonl,no-device.jsonl,capture.py,contract.sh} \
        docs/adr/0092-atom-presentation.md code/examples/presentation.ny code/tests/presentation.sh \
        code/anomalous.presentation/tests/presentation.{ny,matrix} \
        code/anomalous.desk/tests/{desk.ny,desk.matrix,contract.sh} \
        docs/adr/0098-window-folder-picker.md code/anomalous.folder/{readme.md,dimension.nildata,open.ny} \
        code/anomalous.folder/tests/{contract.sh,folder.ny,folder.matrix,linux.ny,linux.sh,linux.py} \
        code/anomalous.html.profile/{readme.md,dimension.nildata,open.ny} \
        code/anomalous.html.profile/tests/{consumer.ny,consumer.matrix,consumer.sh,browser.ny,browser.sh,loopback.py} \
        code/anomalous.html/{readme.md,dimension.nildata,open.ny,sources.sh} \
        code/anomalous.html/examples/{local.matrix,status.nyhtml} \
        code/anomalous.html/tests/{browser.ny,browser.sh,consumer.ny,consumer.matrix,consumer.sh,contract.sh,loopback.py} \
        docs/adr/0096-hosted-tutor-guides.md code/anomalous.tutor/tests/{contract.sh,tutor.ny} code/examples/tutor.{ny,matrix} \
        code/tests/hivemind.sh code/tests/hivemind/{main.ny,author.py,review.hvb} \
        code/interop/darwin/{open.h,reach.nildata,dynamic-reach.nildata,startup-reach.nildata,discovery-reach.nildata,main-reach.nildata,writes-reach.nildata,readme.md} code/tests/darwin.{c,sh} code/tests/darwin_{discovery,main,writes}.c \
        docs/adr/0071-darwin-process-guest.md code/interop/darwin/process-reach.nildata \
        code/tests/darwin_process{.c,.txt,_short.txt} \
        code/anomalous.rite/vessel.h
    while read -r unit pin profile extra || [[ -n $unit ]]; do
        [[ $unit =~ ^anomalous\.[a-z][a-z0-9_]*$ && -n $pin && ( -z $profile || $profile == hosted ) && -z $extra ]] || fail "invalid catalog"
        printf '%s\0' "code/$unit"/{open.ny,dimension.nildata,readme.md}
        if [[ -e code/$unit/open.h ]]; then printf '%s\0' "code/$unit/open.h"; fi
    done <code/kit/catalog
} | sort -zu > "$stage/files"

# Check ancestors too. A tracked directory may have been replaced locally.
while IFS= read -r -d '' file; do
    [[ -f "$file" ]] || fail "missing or non-regular input: $file"
    path=$file
    while :; do
        [[ ! -L "$path" ]] || fail "symlink in input: $path"
        [[ "$path" == */* ]] || break
        path=${path%/*}
    done
done < "$stage/files"

tar --create --format=gnu --mtime=@0 --owner=0 --group=0 --numeric-owner \
    --mode='u=rwX,go=rX' --hard-dereference --no-recursion --transform="s|^|$name/|" \
    --null --files-from="$stage/files" | gzip -n > "$stage/archive"
mv -fT "$stage/archive" "build/$name.tar.gz"
printf '%s\n' "build/$name.tar.gz"
