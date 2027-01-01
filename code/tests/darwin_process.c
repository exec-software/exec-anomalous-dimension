/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * The loader admits one constant array. Compare arguments with slices
 * of that same array and make the selected path visible in the writes.
 */
#include <interop/darwin/open.h>

_Alignas(1) static const char message[] = "Hello, Darwin!\n";

static int matches(const char *value, const char *expected, unsigned length) {
    if (!value)
        return 0;
    for (unsigned i = 0; i < length; ++i)
        if (value[i] != expected[i])
            return 0;
    return value[length] == '\0';
}

int main(int argc, char **argv, char **envp) {
    if (!argv || !envp || (argc != 1 && argc != 3) || argv[argc])
        return 1;
    if (argc == 1) {
        if (!matches(argv[0], message + 7, 6) || envp[0])
            return 1;
        return write(1, message, 15) == 15 ? 0 : 1;
    }

    if (!matches(argv[0], message, 5) || !matches(argv[1], message, 14) ||
        !argv[2] || argv[2][0])
        return 1;
    const char *name = envp[0];
    if (!name || name[0] != 'N' || name[1] != 'A' || name[2] != 'M' ||
        name[3] != 'E' || name[4] != '=' || !matches(name + 5, message + 7, 6))
        return 1;
    const char *empty = envp[1];
    if (!empty || empty[0] != 'E' || empty[1] != 'M' || empty[2] != 'P' ||
        empty[3] != 'T' || empty[4] != 'Y' || empty[5] != '=' || empty[6] || envp[2])
        return 1;

    if (write(1, message, 7) != 7 || write(1, message + 7, 6) != 6)
        return 1;
    return write(1, message + 13, 2) == 2 ? 0 : 1;
}
