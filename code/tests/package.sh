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
    printf '%s\0' docs/adr/{0001-verify-dimension-reach,0002-application-packages,0003-vessel-links,0004-hosted-settings,0005-hosted-approval,0006-application-properties,0007-hosted-wiring,0008-atoma-default-agent,0009-application-inventory,0010-explicit-web-navigation,0011-hosted-html-consumers,0012-desk-removal-and-free-placement,0013-cleanup-approval,0014-djinn-source-package,0015-nil-source-units,0016-reactor-placement,0017-covenant-approval,0018-desk-reordering,0019-optional-website-profiles,0020-lambda-catalogue-imports,0021-darwin-c-interop,0022-darwin-c-guest,0023-darwin-dynamic-guest,0024-darwin-startup-guest,0025-darwin-discovery-guest}.md \
        docs/{integrations,djinn,roadmap}.md scripts/djinn.sh djinn.anomalous-dimension.nildata code/readme.md \
        code/kit/{catalog,cli.ny,manifest.ny,reactor.ny,palette.ny,inventory.ny,nilbuild.sh} code/bridges/{lambda,placement}.ny \
        code/tests/{inventory.ny,inventory.sh,fission_inventory.sh,program_inventory.ny,program_inventory.nildata,program_inventory.sh} code/examples/fission_inventory.ny \
        code/tests/uniscreen.{ny,py,sh} code/tests/{reactor.ny,reactor.sh,oculus_reactor.ny,oculus_reactor.sh,photon_placement.ny,photon_placement.sh,fission_placement.ny,fission_placement.sh} \
        code/tests/{wiring.ny,wiring.sh,oculus_wire.ny,oculus_wire.sh} code/examples/monitor_wire.ny \
        code/tests/{cleanup.ny,cleanup.nildata,cleanup.sh} code/tests/covenant.{ny,matrix,nildata,sh} \
        code/tests/{properties.ny,properties.sh,property_host.py} code/examples/property_host.ny \
        code/tests/{admission.ny,admission.matrix,session.ny,admission.sh,fission.sh,fission_live.ny,fission_live.py,a2e.ny,a2e.py} \
        code/examples/{fission.ny,studio.matrix,studio.nildata,tools.nildata,tools.ny,settings.matrix,workbench.ny,nil.project.nildata} \
        code/tests/{application.ny,applications.sh,settings.ny,persistence.ny,persistence.sh,portable_settings.ny,portable_settings.sh,workbench.sh,lambda.ny,lambda.sh} \
        code/examples/{document.matrix,hello.c,hello.matrix,reflect.ny} \
        code/tests/{backend,bootstrap,c,kit,languages,package,vessel,distribution}.sh code/tests/{interop.c,manifest.ny} \
        code/tests/backend/document.ny code/tests/languages/{rite,warrant}.{matrix,ny} \
        code/anomalous.desk/tests/{desk.ny,desk.matrix,contract.sh} \
        code/anomalous.html.profile/{readme.md,dimension.nildata,open.ny} \
        code/anomalous.html.profile/tests/{consumer.ny,consumer.matrix,consumer.sh,browser.ny,browser.sh,loopback.py} \
        code/anomalous.html/{readme.md,dimension.nildata,open.ny,sources.sh} \
        code/anomalous.html/examples/{local.matrix,status.nyhtml} \
        code/anomalous.html/tests/{browser.ny,browser.sh,consumer.ny,consumer.matrix,consumer.sh,contract.sh,loopback.py} \
        code/tests/hivemind.sh code/tests/hivemind/{main.ny,author.py,review.hvb} \
        code/interop/darwin/{open.h,reach.nildata,dynamic-reach.nildata,startup-reach.nildata,discovery-reach.nildata,readme.md} code/tests/darwin.{c,sh} code/tests/darwin_discovery.c \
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
