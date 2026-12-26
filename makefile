# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

NIL_SDK ?= $(CURDIR)/.execute/toolchain/nil-sdk/bin
export NIL_SDK
export NIL_STRICT_BOUNDS := 1

.PHONY: check kit languages document applications lambda c vessel package verify-package hivemind consumers
check: kit languages document applications c

kit:
	./code/tests/kit.sh
languages:
	./code/tests/languages.sh
document:
	./code/tests/backend.sh
applications:
	./code/tests/applications.sh
hivemind:
	./code/tests/hivemind.sh
consumers:
	DIMENSION_CONSUMERS=1 ./code/tests/lambda.sh
lambda:
	./code/tests/lambda.sh
c:
	./code/tests/c.sh
vessel:
	./code/tests/vessel.sh

package: check
	./code/tests/package.sh

verify-package:
	./code/tests/distribution.sh
