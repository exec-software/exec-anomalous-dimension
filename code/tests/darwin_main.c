/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * The runtime starts main after both initializers and passes its return
 * value to _exit. This client imports only write.
 */
#include <interop/darwin/open.h>

int main(void) {
    _Alignas(1) static const char message[] = "Hello, Darwin!\n";
    return write(1, message, sizeof message - 1) == (long)(sizeof message - 1) ? 0 : 1;
}
