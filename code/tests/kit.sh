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
for name in plan_card_launch plan_card_settings; do
    [[ $(./dimension reach anomalous.application "$name") == proven ]]
done
[[ $(./dimension reach anomalous.properties resolve_card_settings) == proven ]]
./dimension list > "$work/list"
awk '{print $1, $2}' "$work/list" > "$work/catalog"
awk '{print $1, $2}' code/kit/catalog > "$work/expected-catalog"
diff -u "$work/expected-catalog" "$work/catalog"
./dimension json anomalous.rite > "$work/rite.json"
"$NIL_SDK/nilcompiler" --to-json code/anomalous.rite/dimension.nildata > "$work/expected"
diff -u "$work/expected" "$work/rite.json"
[[ $(./dimension reach anomalous.rite session_input_read) == proven ]]
[[ $(./dimension reach anomalous.editor save_editor_document) == proven ]]
./dimension json anomalous.editor | jq -e '
    (.languages | sort) == ["matrix", "ny"] and
    (.reach.proven | sort) == ["edit_document", "editor_dirty", "editor_disk_state",
        "new_editor_document", "open_editor_document", "save_editor_document"]
' >/dev/null
[[ $(./dimension reach anomalous.desk move_desk) == proven ]]
[[ $(./dimension reach anomalous.desk remove_desk) == proven ]]
for name in hardware_read_issue hardware_read_consume; do
    [[ $(./dimension reach anomalous.hardware "$name") == proven ]]
done
[[ $(./dimension reach anomalous.presentation resolve_control) == proven ]]
./dimension json anomalous.presentation | jq -e '
    .opens == ["presentation"] and (.languages | sort) == ["matrix", "ny"] and
    .interop == [] and .reach.specified == [] and
    (.reach.proven | sort) == ["focus_order", "hit_test", "inspect_surface", "resolve_control", "shape_span"]
' >/dev/null
for name in network_device_read network_address_read firewall_policy_read network_read_issue network_read_consume; do
    [[ $(./dimension reach anomalous.network "$name") == proven ]]
done
for name in port_declare endpoint_send endpoint_receive; do
    [[ $(./dimension reach anomalous.rite "$name") == proven ]]
done
[[ $(./dimension reach anomalous.tutor request_tutor) == proven ]]
./dimension json anomalous.tutor | jq -e '
    (.languages | sort) == ["matrix","ny"] and
    (.reach.proven | sort) == ["cancel_tutor", "complete_tutor_step", "present_tutor_step",
        "request_tutor", "retire_tutor_library", "seal_tutor_library", "tutor_catalog", "tutor_prompt"]
' >/dev/null
[[ $(./dimension reach anomalous.rite input_read) == specified ]]
# C-only declarations have a separate reach record. Its names do not
# become operations on the native vessel host.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/reach.nildata > "$work/darwin.json"
jq -e --arg header "$(sha256sum code/interop/darwin/open.h | cut -d' ' -f1)" \
      --arg source "$(sha256sum code/tests/darwin.c | cut -d' ' -f1)" '
    .target == "x86_64-apple-macos11" and .linkage == "static" and .threads == 1 and
    .reach.proven == ["write", "__error", "_exit"] and .reach.specified == [] and
    .evidence.header_sha256 == $header and .evidence.source_sha256 == $source and
    (.evidence.object_sha256 | test("^[0-9a-f]{64}$")) and
    (.evidence.image_sha256 | test("^[0-9a-f]{64}$"))
' "$work/darwin.json" >/dev/null
# The dynamic profile reuses the exact source and object. Its executable
# and single dependency have separate identities from the static proof.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/dynamic-reach.nildata > "$work/dynamic.json"
jq -e --slurpfile original "$work/darwin.json" '
    $original[0] as $static |
    .target == $static.target and .threads == 1 and .linkage == "dynamic" and
    .minimum_os == "12.0" and .install_name == "@rpath/libanomalous_darwin.dylib" and
    .reach.proven == $static.reach.proven and .reach.specified == [] and
    .evidence.header_sha256 == $static.evidence.header_sha256 and
    .evidence.source_sha256 == $static.evidence.source_sha256 and
    .evidence.object_sha256 == $static.evidence.object_sha256 and
    (.evidence.image_sha256 | test("^[0-9a-f]{64}$")) and
    (.evidence.library_sha256 | test("^[0-9a-f]{64}$")) and
    ([$static.evidence.image_sha256, .evidence.image_sha256, .evidence.library_sha256] | unique | length == 3)
' "$work/dynamic.json" >/dev/null
# The startup client keeps the same C inputs. Its first dependency
# imports from the second, which must initialize first.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/startup-reach.nildata > "$work/startup.json"
jq -e --slurpfile original "$work/darwin.json" --slurpfile single "$work/dynamic.json" '
    $original[0] as $static | $single[0] as $dynamic |
    .target == $static.target and .threads == 1 and .linkage == "dynamic" and
    .minimum_os == $dynamic.minimum_os and
    .install_names == [$dynamic.install_name, "@rpath/libanomalous_reply.dylib"] and
    .initializer_order == (.install_names | reverse) and
    .reach.proven == $static.reach.proven and .reach.specified == [] and
    .evidence.header_sha256 == $static.evidence.header_sha256 and
    .evidence.source_sha256 == $static.evidence.source_sha256 and
    .evidence.object_sha256 == $static.evidence.object_sha256 and
    ([$static.evidence.image_sha256, $dynamic.evidence.image_sha256, $dynamic.evidence.library_sha256,
      .evidence.image_sha256, .evidence.library_sha256, .evidence.reply_sha256] |
        all(test("^[0-9a-f]{64}$")) and (unique | length == 6))
' "$work/startup.json" >/dev/null
# The other executable imports only from bindings. Its second library
# is reachable through bindings, and the two providers stay unchanged.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/discovery-reach.nildata > "$work/discovery.json"
jq -e --slurpfile original "$work/startup.json" \
      --arg source "$(sha256sum code/tests/darwin_discovery.c | cut -d' ' -f1)" '
    $original[0] as $startup |
    .target == $startup.target and .threads == 1 and .linkage == "dynamic" and
    .minimum_os == $startup.minimum_os and
    .install_names == [$startup.install_names[0]] and .indirect == [$startup.install_names[1]] and
    .initializer_order == $startup.initializer_order and
    .reach.proven == ["write", "_exit"] and .reach.specified == [] and
    .evidence.header_sha256 == $startup.evidence.header_sha256 and
    .evidence.source_sha256 == $source and .evidence.source_sha256 != $startup.evidence.source_sha256 and
    .evidence.library_sha256 == $startup.evidence.library_sha256 and
    .evidence.reply_sha256 == $startup.evidence.reply_sha256 and
    ([.evidence.object_sha256, .evidence.image_sha256, $startup.evidence.object_sha256,
      $startup.evidence.image_sha256, .evidence.library_sha256, .evidence.reply_sha256] |
        all(test("^[0-9a-f]{64}$")) and (unique | length == 6))
' "$work/discovery.json" >/dev/null
# The new object returns from main. Its entry shim introduces the exit
# import, so only write belongs to the C client's reach record.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/main-reach.nildata > "$work/main.json"
jq -e --slurpfile original "$work/discovery.json" \
      --arg source "$(sha256sum code/tests/darwin_main.c | cut -d' ' -f1)" '
    $original[0] as $other |
    .target == $other.target and .threads == 1 and .client_entry == "main" and
    .linkage == $other.linkage and .minimum_os == $other.minimum_os and
    .install_names == $other.install_names and .indirect == $other.indirect and
    .initializer_order == $other.initializer_order and
    .reach.proven == ["write"] and .reach.specified == [] and
    .evidence.header_sha256 == $other.evidence.header_sha256 and
    .evidence.source_sha256 == $source and .evidence.source_sha256 != $other.evidence.source_sha256 and
    .evidence.library_sha256 == $other.evidence.library_sha256 and
    .evidence.reply_sha256 == $other.evidence.reply_sha256 and
    ([.evidence.object_sha256, .evidence.image_sha256, $other.evidence.object_sha256,
      $other.evidence.image_sha256, .evidence.library_sha256, .evidence.reply_sha256] |
        all(test("^[0-9a-f]{64}$")) and (unique | length == 6))
' "$work/main.json" >/dev/null
# Splitting the greeting changes the client code and its image. The
# exports, providers, dependency order and public calls stay the same.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/writes-reach.nildata > "$work/writes.json"
jq -e --slurpfile single "$work/main.json" --slurpfile other "$work/discovery.json" \
      --arg source "$(sha256sum code/tests/darwin_writes.c | cut -d' ' -f1)" '
    def contract: [.target, .threads, .client_entry, .linkage, .minimum_os, .install_names,
                   .indirect, .initializer_order, .reach.proven, .reach.specified,
                   .evidence.header_sha256, .evidence.library_sha256, .evidence.reply_sha256];
    .write_counts == [7, 6, 2] and (contract == ($single[0] | contract)) and
    .evidence.source_sha256 == $source and
    .evidence.source_sha256 != $single[0].evidence.source_sha256 and
    ([.evidence.object_sha256, .evidence.image_sha256, $single[0].evidence.object_sha256,
      $single[0].evidence.image_sha256, $other[0].evidence.object_sha256, $other[0].evidence.image_sha256,
      .evidence.library_sha256, .evidence.reply_sha256] |
        all(test("^[0-9a-f]{64}$")) and (unique | length == 8))
' "$work/writes.json" >/dev/null
# One process image accepts two launch files. Pin both records even
# when testing the published kit without a guest checkout.
"$NIL_SDK/nilcompiler" --to-json code/interop/darwin/process-reach.nildata > "$work/process.json"
jq -e --slurpfile writes "$work/writes.json" --slurpfile single "$work/main.json" \
      --arg source "$(sha256sum code/tests/darwin_process.c | cut -d' ' -f1)" \
      --arg full "$(sha256sum code/tests/darwin_process.txt | cut -d' ' -f1)" \
      --arg short "$(sha256sum code/tests/darwin_process_short.txt | cut -d' ' -f1)" '
    def contract: [.target, .threads, .client_entry, .linkage, .minimum_os, .install_names,
                   .indirect, .initializer_order, .reach.proven, .reach.specified,
                   .evidence.header_sha256, .evidence.library_sha256, .evidence.reply_sha256];
    (contract == ($writes[0] | contract)) and
    .full == {argc:3, envc:2, write_counts:[7, 6, 2]} and
    .short == {argc:1, envc:0, write_counts:[15]} and
    .evidence.source_sha256 == $source and
    .evidence.full_sha256 == $full and .evidence.short_sha256 == $short and
    ([.evidence.object_sha256, .evidence.image_sha256, $single[0].evidence.object_sha256,
      $single[0].evidence.image_sha256, $writes[0].evidence.object_sha256, $writes[0].evidence.image_sha256,
      .evidence.library_sha256, .evidence.reply_sha256, $full, $short] |
        all(test("^[0-9a-f]{64}$")) and (unique | length == 10))
' "$work/process.json" >/dev/null
jq -e '([.reach.proven[], .reach.specified[]] | all(. != "write" and . != "__error" and . != "_exit"))' \
    "$work/rite.json" >/dev/null
[[ $(./dimension reach anomalous.permissions resolve_permission_link) == proven ]]
./dimension json anomalous.permissions | jq -e '
    (.languages | sort) == ["matrix", "ny"] and
    (.reach.proven | sort) == ["permission_rows", "project_permissions",
        "resolve_permission_link", "retire_permissions"]
' >/dev/null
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
expect_error unknown ./dimension reach anomalous.hardware resize_bar
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/hardware.o" anomalous.hardware
[[ ! -e $work/hardware.o ]]
expect_error unknown ./dimension reach anomalous.editor write_file
expect_error 'requires the hosted' ./dimension build code/examples/editor.matrix "$work/editor.o" anomalous.editor
[[ ! -e $work/editor.o ]]
expect_error unknown ./dimension reach anomalous.network firewall_write
expect_error unknown ./dimension reach anomalous.presentation program_display
expect_error 'requires the hosted' ./dimension build code/examples/presentation.ny "$work/presentation.o" anomalous.presentation
expect_error 'Usage: dimension' ./dimension presentation unexpected
[[ ! -e $work/presentation.o ]]
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/network.o" anomalous.network
[[ ! -e $work/network.o ]]
expect_error 'requires the hosted' ./dimension build code/examples/reflect.ny "$work/rejected.o" --reflect
expect_error unknown ./dimension reach anomalous.tutor execute_action
expect_error 'requires the hosted' ./dimension build code/examples/tutor.matrix "$work/tutor.o" anomalous.tutor
[[ ! -e $work/tutor.o ]]
expect_error 'invalid dimension name' ./dimension show anomalous.../oops
expect_error 'unknown dimension' ./dimension show anomalous.absent

# The folder contract remains discoverable even without a compatible UI
# book. A comment or similarly named helper is not the public operation.
if grep -q '^anomalous[.]folder ' "$work/list"; then exit 1; fi
[[ $(./dimension reach anomalous.folder request_folder) == proven ]]
./dimension json anomalous.folder | jq -e '
    (.languages | sort) == ["matrix", "ny"] and
    (.reach.proven | sort) == ["cancel_folder", "finish_folder", "request_folder"]
' >/dev/null
expect_error unknown ./dimension reach anomalous.folder grant_folder
expect_error 'requires the hosted' ./dimension build code/examples/hello.matrix "$work/folder.o" anomalous.folder
old_ui="$work/old UI"
mkdir -p "$old_ui/nilstd/ui"
for tool in nilcompiler nilinterpreter; do ln -s "$NIL_SDK/$tool" "$old_ui/$tool"; done
printf '%s\n' '!!! public choose-folder receives surface as Window' \
    'public choose-folder-preview receives surface as Window' > "$old_ui/nilstd/ui/package.matrix"
expect_error 'requires public nil.std.ui.choose_folder' env NIL_SDK="$old_ui" \
    ./dimension stage "$work/no-folder" anomalous.warrant anomalous.folder
printf '%s\n' retained > "$work/folder.nil"
expect_error 'requires public nil.std.ui.choose_folder' env NIL_SDK="$old_ui" \
    ./dimension build code/examples/hello.matrix "$work/folder.nil" anomalous.folder
[[ ! -e $work/folder.o && ! -e $work/no-folder && $(<"$work/folder.nil") == retained ]]

expect_error unknown ./dimension reach anomalous.permissions grant_permission
expect_error unknown ./dimension reach anomalous.permissions revoke_permission
expect_error 'requires the hosted' ./dimension build code/examples/permissions.ny "$work/permissions.o" anomalous.permissions
[[ ! -e $work/permissions.o ]]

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
