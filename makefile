# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

NIL_SDK ?= $(CURDIR)/.execute/toolchain/nil-sdk/bin
export NIL_SDK
export NIL_STRICT_BOUNDS := 1

.PHONY: html-profile html-profile-consumer html html-consumer html-contract html-https portable-settings check kit languages document applications lambda c cc cc-gnu cc-gnu-projects cc-integer cc-charconv cc-file cc-exit cc-exit-guest cc-assert cc-python-table cc-ports cc-streams cc-streams-guest cc-input cc-data cc-data-guest cc-large cc-expanded cc-expanded-limits cc-standards cc-string-view cc-vector cc-sort cc-sort-guest cc-ndk cc-make cc-cmake cc-debug cc-library-search cc-cmake-guest cc-hag-words cc-hag-registry cc-hag-allocator cc-hag-standalone cc-hag-snapshot cc-vessel cc-console cc-loader cc-hag cc-hag-vessel vessel package verify-package hivemind consumers admission cleanup covenant properties wiring reactor inventory fission-inventory program-inventory oculus-wiring oculus-reactor uniscreen photon-placement fission-placement fission fission-live fission-anomalous a2e darwin darwin-guest darwin-dynamic-guest darwin-startup-guest darwin-discovery-guest network hardware darwin-main darwin-main-guest darwin-writes darwin-writes-guest darwin-process darwin-process-guest
.PHONY: presentation
check: kit languages document applications admission cleanup covenant network hardware presentation properties wiring reactor inventory portable-settings c

kit:
	./code/tests/kit.sh
.PHONY: folder folder-linux
folder:
	./code/anomalous.folder/tests/contract.sh
folder-linux:
	./code/anomalous.folder/tests/linux.sh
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
.PHONY: editor editor-check
check: editor-check
editor-check:
	./code/tests/editor.sh --if-supported
editor:
	./code/tests/editor.sh
applications:
	./code/tests/applications.sh
admission:
	./code/tests/admission.sh
cleanup:
	./code/tests/cleanup.sh
hardware:
	./code/anomalous.hardware/tests/contract.sh
network:
	./code/anomalous.network/tests/contract.sh
presentation:
	./code/tests/presentation.sh
covenant:
	./code/tests/covenant.sh
portable-settings:
	./code/tests/portable_settings.sh
.PHONY: permissions
check: permissions
permissions:
	./code/anomalous.permissions/tests/contract.sh
properties:
	./code/tests/properties.sh
wiring:
	./code/tests/wiring.sh
.PHONY: tutor
check: tutor
tutor:
	./code/anomalous.tutor/tests/contract.sh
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
cc-exit:
	./code/tests/cc-exit-headers.sh
	./code/tests/cc-exit.sh
cc-exit-guest: cc-exit
	./code/tests/cc-exit-guest.sh
cc-assert:
	./code/tests/cc-assert.sh
.PHONY: cc-heap-model cc-heap-usage
cc-heap-model:
	./code/tests/cc-heap-model.sh
cc-heap-usage: cc-heap-model
	./code/tests/cc-heap-usage.sh
cc-ports: cc-heap-model

.PHONY: cc-arena-usage
cc-arena-usage:
	./code/tests/cc-arena-usage.sh
cc-ports: cc-arena-usage

.PHONY: cc-arena cc-stack-usage cc-checked-usage
cc-arena:
	./code/tests/cc-arena.sh
cc-stack-usage:
	./code/tests/cc-stack-usage.sh
cc-checked-usage:
	./code/tests/cc-checked.sh --stack-usage

.PHONY: cc-ostream cc-nil-contracts
cc-ostream:
	./code/tests/cc-ostream.sh
cc-nil-contracts:
	./code/tests/cc-nil-contracts.sh
cc-ports: cc-ostream

.PHONY: cc-a2e-pattern
cc-a2e-pattern:
	./code/tests/cc-a2e-pattern.sh
ifeq ($(ANOMALOUS_TEST_A2E_PATTERN),1)
cc-ports: cc-a2e-pattern
endif

.PHONY: cc-deque
cc-deque:
	./code/tests/cc-deque.sh

.PHONY: cc-checked
cc-checked:
	./code/tests/cc-checked.sh

.PHONY: cc-exceptions cc-exceptions-link
cc-exceptions-link:
	./code/tests/cc-exceptions-link.sh
cc-exceptions: cc-exceptions-link
	./code/tests/cc-exceptions.sh
ifeq ($(ANOMALOUS_TEST_EXCEPTIONS),1)
cc-ports: cc-deque
cc-ports: cc-exceptions cc-checked
ifneq ($(strip $(NIL_FRAMEWORK_ROOT)),)
cc-ports: cc-nil-contracts
endif
endif

.PHONY: cc-rtti
cc-rtti:
	./code/tests/cc-rtti.sh
ifeq ($(ANOMALOUS_TEST_RTTI),1)
cc-ports: cc-rtti
endif

.PHONY: cc-python-numeric
cc-python-numeric:
	./code/tests/cc-python-numeric.sh
cc-python-table:
	./code/tests/cc-python-table.sh
.PHONY: cc-setjmp cc-hag-slab
cc-setjmp:
	./code/tests/cc-setjmp.sh
cc-hag-slab:
	./code/tests/hag-slab.sh
cc-ports: cc-setjmp cc-hag-slab
# Repeat the port comparisons with the GNU C++ atomic tests enabled.
# CPython development files and the NIL compiler checkout are optional.
# The CPU profile needs both a matching NIL driver and a matching OS.
.PHONY: cc-fp cc-fp-link cc-fp-state cc-hag-fp cc-binary32 cc-math cc-fp-format cc-fp-parse cc-statistics
cc-fp-parse:
	./code/tests/cc-fp-parse.sh
cc-statistics:
	./code/tests/cc-statistics.sh
cc-math:
	./code/tests/cc-math.sh
cc-fp-format:
	./code/tests/cc-fp-format.sh
cc-fp-link:
	./code/tests/cc-fp-link.sh
cc-fp-state:
	python3 -B code/tests/console/startup.py
	./code/tests/cc-fp-state.sh
cc-hag-fp:
	./code/tests/hag-standalone.sh --x87-sse2
cc-binary32:
	./code/tests/cc-binary32.sh
cc-fp: cc-fp-link cc-fp-state cc-hag-fp cc-math cc-fp-format cc-fp-parse cc-statistics
ifneq ($(strip $(NIL_COMPILER_ROOT)),)
cc-fp: cc-binary32
endif
ifeq ($(ANOMALOUS_TEST_FP),1)
cc-ports: cc-fp
endif
cc-ports: export ANOMALOUS_TEST_GXX := 1
cc-ports: cc-large cc-expanded cc-arena cc-startup cc-writable cc-stdout-file cc-time cc-string cc-data-guest cc-assert cc-hag-registry cc-hag-standalone cc-hag-words cc-hag-usage
ifeq ($(ANOMALOUS_TEST_PYTHON),1)
cc-ports: cc-python-table
endif
ifeq ($(ANOMALOUS_TEST_PYTHON_NUMERIC),1)
cc-ports: cc-python-numeric
endif
ifneq ($(strip $(NIL_COMPILER_ROOT)),)
cc-ports: cc-bindings
endif
cc-ports:
	@help=$$("$${NILCC:-$$NIL_SDK/nilcc}" --help) || exit $$?; \
	case "$$help" in *--static-lifetimes*) \
		./code/tests/cc-lifetimes.sh || exit $$?; \
		case "$$help" in *-gline-tables-only*) ./code/tests/cc-heap-usage.sh ;; esac ;; \
	esac
.PHONY: cc-lifetimes
cc-lifetimes:
	./code/tests/cc-lifetimes.sh
cc-streams:
	./code/tests/cc-streams.sh
cc-streams-guest: cc-streams
	./code/tests/cc-streams-guest.sh
cc-input: cc-file cc-streams
	python3 -B code/tests/console/loader.py
	./code/tests/cc-input.sh
.PHONY: cc-calendar cc-time
cc-calendar:
	./code/tests/cc-calendar.sh
cc-time: cc-calendar
	./code/tests/cc-time.sh
.PHONY: cc-compact-headers
cc-compact-headers:
	./code/tests/cc-compact-headers.sh
ifneq ($(strip $(HAG_ROOT)),)
	./code/tests/cc-input.sh --compact-headers
endif
ifeq ($(ANOMALOUS_TEST_COMPACT_HEADERS),1)
cc-ports: cc-compact-headers
endif

.PHONY: cc-zpipe
cc-zpipe:
	./code/tests/cc-zpipe.sh
ifeq ($(ANOMALOUS_TEST_ZPIPE),1)
cc-ports: cc-zpipe
endif

.PHONY: cc-result
cc-result:
	python3 -B code/tests/console/startup.py
	./code/tests/cc-result.sh
ifeq ($(ANOMALOUS_TEST_RESULT),1)
cc-ports: cc-result
endif

.PHONY: cc-descriptors
cc-descriptors:
	./code/tests/cc-descriptors.sh
cc-ports: cc-descriptors

.PHONY: cc-writable cc-stdout-file
cc-writable:
	python3 -B code/tests/console/startup.py
	./code/tests/cc-writable.sh
cc-stdout-file:
	./code/tests/cc-stdout-file.sh
.PHONY: cc-startup
cc-startup:
	python3 -B code/tests/console/startup.py
	./code/tests/cc-startup.sh
cc-data:
	./code/tests/cc-data.sh
cc-data-guest: cc-data
	./code/tests/cc-data-guest.sh
cc-large:
	python3 -B code/tests/console/loader.py
	./code/tests/cc-large.sh
cc-expanded:
	python3 -B code/tests/console/loader.py
	./code/tests/cc-expanded.sh
cc-expanded-limits:
	./code/tests/cc-expanded-limits.sh
cc-standards:
	./code/tests/cc-standards.sh
.PHONY: cc-string cc-bindings
cc-string:
	./code/tests/cc-string.sh
cc-bindings:
	./code/tests/cc-bindings.sh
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
.PHONY: cc-hag-usage
cc-hag-usage:
	./code/tests/hag-usage.sh
cc-hag-words:
	./code/tests/hag-words.sh
cc-hag-registry:
	./code/tests/hag-registry.sh
cc-hag-allocator:
	./code/tests/hag-allocator.sh
cc-hag-standalone:
	./code/tests/hag-standalone.sh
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
darwin:
	./code/tests/darwin.sh
darwin-main:
	./code/tests/darwin.sh --main
darwin-main-guest:
	./code/tests/darwin.sh --main-guest
darwin-writes:
	./code/tests/darwin.sh --writes
darwin-writes-guest:
	./code/tests/darwin.sh --writes-guest
darwin-process:
	./code/tests/darwin.sh --process
darwin-process-guest:
	./code/tests/darwin.sh --process-guest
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
