# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

NIL_SDK ?= $(CURDIR)/.execute/toolchain/nil-sdk/bin
export NIL_SDK
export NIL_STRICT_BOUNDS := 1

.PHONY: check kit languages document applications lambda c cc cc-gnu cc-gnu-projects cc-integer cc-charconv cc-file cc-streams cc-streams-guest cc-input cc-large cc-string-view cc-vector cc-sort cc-sort-guest cc-ndk cc-make cc-cmake cc-debug cc-library-search cc-cmake-guest cc-hag-words cc-hag-registry cc-hag-allocator cc-hag-snapshot cc-vessel cc-console cc-loader cc-hag cc-hag-vessel vessel package verify-package hivemind consumers admission cleanup properties wiring oculus-wiring fission fission-live fission-anomalous a2e
check: kit languages document applications admission cleanup properties wiring c

kit:
	./code/tests/kit.sh
languages:
	./code/tests/languages.sh
document:
	./code/tests/backend.sh
applications:
	./code/tests/applications.sh
admission:
	./code/tests/admission.sh
cleanup:
	./code/tests/cleanup.sh
properties:
	./code/tests/properties.sh
wiring:
	./code/tests/wiring.sh
oculus-wiring:
	./code/tests/oculus_wire.sh
fission:
	./code/tests/fission.sh
fission-live:
	python3 -B code/tests/fission_live.py
fission-anomalous:
	python3 -B code/tests/fission_live.py "$${ANOMALOUS_IMAGE:?Set ANOMALOUS_IMAGE to a trusted Anomalous boot image}"
a2e:
	python3 -B code/tests/a2e.py
hivemind:
	./code/tests/hivemind.sh
consumers:
	DIMENSION_CONSUMERS=1 ./code/tests/lambda.sh
	DIMENSION_CONSUMERS=1 ./code/tests/wiring.sh
lambda:
	./code/tests/lambda.sh
c:
	./code/tests/c.sh
cc:
	./code/tests/cc.sh
cc-gnu:
	ANOMALOUS_TEST_GXX=1 ./code/tests/cc.sh
cc-gnu-projects:
	./code/tests/cc-gnu-projects.sh
cc-integer:
	./code/tests/cc-integer.sh
cc-charconv:
	./code/tests/cc-charconv.sh
cc-file:
	./code/tests/cc-file.sh
cc-streams:
	./code/tests/cc-streams.sh
cc-streams-guest: cc-streams
	./code/tests/cc-streams-guest.sh
cc-input: cc-file cc-streams
	python3 -B code/tests/console/loader.py
	./code/tests/cc-input.sh
cc-large:
	python3 -B code/tests/console/loader.py
	./code/tests/cc-large.sh
cc-string-view:
	./code/tests/cc-string-view.sh
cc-vector:
	./code/tests/cc-vector.sh
cc-sort:
	./code/tests/cc-sort.sh
cc-sort-guest: cc-sort
	./code/tests/cc-sort-guest.sh
cc-make:
	./code/tests/cc-make.sh
cc-debug:
	./code/tests/cc-debug.sh
cc-library-search:
	./code/tests/cc-library-search.sh
cc-cmake: cc-library-search
	./code/tests/cc-cmake.sh
cc-hag-words:
	./code/tests/hag-words.sh
cc-hag-registry:
	./code/tests/hag-registry.sh
cc-hag-allocator:
	./code/tests/hag-allocator.sh
cc-cmake-guest: cc-cmake cc-ndk
	./code/tests/cc-cmake-guest.sh
cc-ndk:
	./code/tests/cc-ndk.sh
cc-hag-snapshot:
	./code/tests/hag-snapshot.sh
cc-loader:
	python3 -B code/tests/console/loader.py
	./code/tests/cc-loader.sh

cc-console:
	python3 -B code/tests/console/transcript.py
	./code/tests/cc-console.sh
cc-hag-vessel:
	./code/tests/hag/boot.sh
cc-hag:
	./code/tests/hag.sh
cc-vessel:
	./code/tests/cc_vessel.sh
vessel:
	./code/tests/vessel.sh

package: check
	./code/tests/package.sh

verify-package:
	./code/tests/distribution.sh
