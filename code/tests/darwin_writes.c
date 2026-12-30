/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Write the same greeting as darwin_main.c in three calls. A short
 * write or an error stops the program before it issues another call.
 */
#include <interop/darwin/open.h>

int main(void) {
    _Alignas(1) static const char message[] = "Hello, Darwin!\n";
    if (write(1, message, 7) != 7)
        return 1;
    if (write(1, message + 7, 6) != 6)
        return 1;
    return write(1, message + 13, 2) == 2 ? 0 : 1;
}
