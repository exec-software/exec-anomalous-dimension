# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

NIL_SDK ?= $(CURDIR)/.execute/toolchain/nil-sdk/bin
export NIL_SDK
export NIL_STRICT_BOUNDS := 1

.PHONY: html-profile html-profile-consumer html html-consumer html-contract html-https portable-settings check kit languages document applications lambda c darwin darwin-guest darwin-dynamic-guest darwin-startup-guest darwin-discovery-guest vessel package verify-package hivemind consumers admission cleanup covenant properties wiring reactor inventory fission-inventory program-inventory oculus-wiring oculus-reactor uniscreen photon-placement fission-placement fission fission-live fission-anomalous a2e
check: kit languages document applications admission cleanup covenant properties wiring reactor inventory portable-settings c

kit:
	./code/tests/kit.sh
html-profile-consumer:
	./code/anomalous.html.profile/tests/consumer.sh
html-profile: html-profile-consumer
	./code/anomalous.html.profile/tests/browser.sh
html-consumer:
	./code/anomalous.html/tests/consumer.sh
html-contract: html-consumer
	./code/anomalous.html/tests/contract.sh
html: html-contract
	DIMENSION_HTML_HTTPS=0 ./code/anomalous.html/tests/browser.sh
html-https: html-contract
	DIMENSION_HTML_HTTPS=1 ./code/anomalous.html/tests/browser.sh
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
covenant:
	./code/tests/covenant.sh
portable-settings:
	./code/tests/portable_settings.sh
properties:
	./code/tests/properties.sh
wiring:
	./code/tests/wiring.sh
reactor:
	./code/tests/reactor.sh
inventory:
	./code/tests/inventory.sh
fission-inventory:
	./code/tests/fission_inventory.sh
program-inventory:
	./code/tests/program_inventory.sh
oculus-reactor:
	./code/tests/oculus_reactor.sh
uniscreen:
	./code/tests/uniscreen.sh
photon-placement:
	./code/tests/photon_placement.sh
fission-placement:
	./code/tests/fission_placement.sh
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
