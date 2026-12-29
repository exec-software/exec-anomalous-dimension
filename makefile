# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

NIL_SDK ?= $(CURDIR)/.execute/toolchain/nil-sdk/bin
export NIL_SDK
export NIL_STRICT_BOUNDS := 1

.PHONY: check kit languages document applications lambda c darwin darwin-guest darwin-dynamic-guest darwin-startup-guest darwin-discovery-guest vessel package verify-package hivemind consumers admission cleanup properties wiring oculus-wiring fission fission-live fission-anomalous a2e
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
darwin:
	./code/tests/darwin.sh
darwin-guest:
	./code/tests/darwin.sh --guest
darwin-dynamic-guest:
	./code/tests/darwin.sh --dynamic-guest
darwin-startup-guest:
	./code/tests/darwin.sh --startup-guest
darwin-discovery-guest:
	./code/tests/darwin.sh --discovery-guest
vessel:
	./code/tests/vessel.sh

package: check
	./code/tests/package.sh

verify-package:
	./code/tests/distribution.sh
