#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK
mkdir -p build
work=$(mktemp -d "$PWD/build/test-kit.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

"$NIL_SDK/nilcompiler" -q --no-bundle -I "$NIL_SDK" -o "$work/test.nil" \
    code/tests/manifest.ny code/kit/manifest.ny
"$NIL_SDK/nilinterpreter" --strict-bounds --no-ai "$work/test.nil"
./dimension check
./dimension build code/examples/reflect.ny "$work/reflect.nil" --reflect
[[ $("$NIL_SDK/nilinterpreter" --no-ai "$work/reflect.nil") == proven ]]
./dimension list > "$work/list"
awk '{print $1, $2}' "$work/list" > "$work/catalog"
awk '{print $1, $2}' code/kit/catalog > "$work/expected-catalog"
diff -u "$work/expected-catalog" "$work/catalog"
./dimension json anomalous.rite > "$work/rite.json"
"$NIL_SDK/nilcompiler" --to-json code/anomalous.rite/dimension.nildata > "$work/expected"
diff -u "$work/expected" "$work/rite.json"
[[ $(./dimension reach anomalous.rite session_input_read) == proven ]]
[[ $(./dimension reach anomalous.desk move_desk) == proven ]]
[[ $(./dimension reach anomalous.desk remove_desk) == proven ]]
for name in network_device_read network_address_read firewall_policy_read network_read_issue network_read_consume; do
    [[ $(./dimension reach anomalous.network "$name") == proven ]]
done
for name in port_declare endpoint_send endpoint_receive; do
    [[ $(./dimension reach anomalous.rite "$name") == proven ]]
done
[[ $(./dimension reach anomalous.rite input_read) == specified ]]
./dimension show anomalous.warrant > "$work/warrant"
grep -q 'open  attendance alone' "$work/warrant"

expect_error() {
    local message=$1
    shift
    if "$@" > "$work/output" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    if ! grep -Fq "$message" "$work/output"; then
        cat "$work/output" >&2
        echo "Expected '$message' from $*" >&2
        exit 1
    fi
}
expect_error unknown ./dimension reach anomalous.rite console
expect_error unknown ./dimension reach anomalous.network firewall_write
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/network.o" anomalous.network
[[ ! -e $work/network.o ]]
expect_error 'requires the hosted' ./dimension build code/examples/reflect.ny "$work/rejected.o" --reflect
expect_error 'invalid dimension name' ./dimension show anomalous.../oops
expect_error 'unknown dimension' ./dimension show anomalous.absent

# The optional host can be inspected without pulling its external sources
# into the pinned release set. Failed staging and builds publish nothing.
[[ $(./dimension reach anomalous.html load_web) == proven ]]
[[ $(./dimension reach anomalous.html.profile mount_profile_html) == proven ]]
if grep -Eq '^anomalous[.]html([.]| )' "$work/list"; then exit 1; fi
expect_error 'unknown' ./dimension reach anomalous.html mount_profile_html
expect_error 'invalid dimension name' ./dimension show anomalous.html.other
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/profile.o" anomalous.html.profile
mkdir -p "$work/old/nilwebview" "$work/old/nilweb/template"
expect_error 'nilwebview/profile.matrix' env NILWEBVIEW_SRC="$work/old" NILWEB_SRC="$work/old" \
    ./dimension stage "$work/no-profile" anomalous.html.profile
[[ ! -e $work/profile.o && ! -e $work/no-profile ]]
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/optional.o" anomalous.html
expect_error 'NILWEBVIEW_SRC' env NILWEBVIEW_SRC="$work/absent" ./dimension stage "$work/no-html" anomalous.html
mkdir -p "$work/sources/nilwebview"
expect_error 'NILWEB_SRC' env NILWEBVIEW_SRC="$work/sources" NILWEB_SRC="$work/absent" \
    ./dimension build code/examples/hello.matrix "$work/no-web.nil" anomalous.html
[[ ! -e $work/optional.o && ! -e $work/no-html && ! -e $work/no-web.nil ]]

# The composite supplies its two imports once, even if a caller names them
# too. Direct duplicates remain errors, and hosting is required.
expect_error 'duplicate dimension' ./dimension stage "$work/duplicate" anomalous.warrant anomalous.warrant
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/bad.o" anomalous.admission
[[ ! -e $work/duplicate && ! -e $work/bad.o ]]
cat >"$work/composite.ny" <<'NY'
module tests.composite
import anomalous.admission
import anomalous.application
import anomalous.warrant

fn main() -> i32
    if not open_application("").is_error() then return 1 end if
    if link_name(link_expose) != "expose" then return 2 end if
    return 0
end fn
NY
# A caller's adjacent module cannot replace a checked kit dependency.
mkdir "$work/anomalous"
echo 'invalid shadow module' > "$work/anomalous/warrant.ny"
./dimension build "$work/composite.ny" "$work/app.nil" anomalous.warrant anomalous.admission anomalous.application
"$NIL_SDK/nilinterpreter" --no-ai --strict-bounds "$work/app.nil"
includes="$work/composite imports"
./dimension stage "$includes" anomalous.admission
for name in admission application warrant; do
    cmp "code/anomalous.$name/open.ny" "$includes/anomalous/$name.ny"
    cmp "code/anomalous.$name/dimension.nildata" "$includes/manifests/anomalous.$name.nildata"
done
[[ ! -e $includes/anomalous/rite.ny ]]
"$NIL_SDK/nilcompiler" -q --no-bundle -I "$includes" -I "$NIL_SDK" -o "$work/staged.nil" "$work/composite.ny"
"$NIL_SDK/nilinterpreter" --no-ai --strict-bounds "$work/staged.nil"

# Check the public build command as an external developer, including spaces
# in paths and keeping the previous output when compilation fails.
cp code/examples/hello.matrix "$work/my app.matrix"
kit=$PWD/dimension
(
    cd "$work"
    "$kit" build "my app.matrix" "my app.nil" anomalous.warrant
    cp "my app.nil" saved.nil
    [[ $("$NIL_SDK/nilinterpreter" --no-ai "my app.nil") == 'Queue the outward action for review.' ]]
    echo 'not Ny source' > invalid.ny
    if "$kit" build invalid.ny "my app.nil" anomalous.warrant >log 2>&1; then exit 1; fi
    cmp saved.nil "my app.nil"
)

# Some SDKs bound the reflection report by its byte length. Exercise a
# deeply nested library root and require a complete report after staging.
deep="$work/installed/$(printf '%0160d' 0)/sdk"
mkdir -p "$deep"
cp -RH -- "$NIL_SDK/nilstd" "$deep/nilstd"
for tool in nilcompiler nilinterpreter; do ln -s "$NIL_SDK/$tool" "$deep/$tool"; done
NIL_SDK="$deep" ./dimension stage "$work/long-include" anomalous.properties >/dev/null
cmp code/anomalous.properties/open.ny "$work/long-include/anomalous/properties.ny"

# An SDK advertising primary reflection must actually provide a complete
# primary report. A successful whole-program fallback would hide bad scope.
probe="$work/reflection"
mkdir "$probe"
ln -s "$NIL_SDK/nilinterpreter" "$probe/nilinterpreter"
ln -s "$NIL_SDK/nilstd" "$probe/nilstd"
export REAL_COMPILER="$NIL_SDK/nilcompiler"
cat >"$probe/nilcompiler" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
if [[ $1 == --help ]]; then echo '[--reflection-primary]'; exit 0; fi
if [[ " $* " == *" --reflection-primary "* ]]; then
    # Simulate an inconsistent new compiler even on a legacy SDK.
    args=()
    for arg in "$@"; do
        if [[ $arg != --reflection-primary ]]; then args+=("$arg"); fi
    done
    "$REAL_COMPILER" "${args[@]}" | jq -c '
        .source as $unit |
        .reflection.declarations |= map(select(.source_path == $unit)) |
        .reflection.scope = "primary" | '"$CHANGE"
else
    exec "$REAL_COMPILER" "$@"
fi
SH
chmod +x "$probe/nilcompiler"
for change in 'del(.reflection.scope)' '.reflection.scope = "all"' '.reflection.declarations[0].source_path = "other"'; do
    expect_error 'hosted analysis failed' env NIL_SDK="$probe" CHANGE="$change" ./dimension stage "$work/rejected" anomalous.desk
done
for field in '.reflection.truncated = true' '.reflection.semantic_checked = false' '.success = false'; do
    expect_error 'expected complete, checked compiler reflection' env NIL_SDK="$probe" CHANGE="$field" ./dimension stage "$work/rejected" anomalous.desk
done
[[ ! -e $work/rejected ]]

# Exercise drift detection in a separate tree. No test rewrites a user file.
cp dimension "$work/"
mkdir -p "$work/code"
cp -R code/kit code/anomalous.rite "$work/code/"
echo 'anomalous.rite v2' > "$work/code/kit/catalog"
expect_error 'version differs' "$work/dimension" check
echo 'anomalous.rite v1' > "$work/code/kit/catalog"
rm "$work/code/anomalous.rite/open.h"
expect_error 'C interop' "$work/dimension" check
cp code/anomalous.rite/open.h "$work/code/anomalous.rite/"
sed -i 's/^pub fn task_yield/fn task_yield/' "$work/code/anomalous.rite/open.ny"
expect_error 'missing public function task_yield' "$work/dimension" check
sed -i 's/^fn task_yield/pub fn extra/' "$work/code/anomalous.rite/open.ny"
expect_error 'unlisted public function extra' "$work/dimension" check
echo "CLI, external build and compiler reflection checks passed"
