/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * This client needs only the bindings library. Its write wrapper must
 * still find the Ny result function in the transitive reply library.
 */
#include <interop/darwin/open.h>

int darwin_consumer(void) {
    static const char message[] = "relocated\n";
    if (write(-1, message, sizeof message - 1) != -1) {
        return 1;
    }
    if (write(1, message, sizeof message - 1) != 10) {
        return 2;
    }
    _exit(0);
}
