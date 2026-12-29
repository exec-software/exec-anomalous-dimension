// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cctype>
#include <cstdio>

extern "C" int test_cpp_ctype(void) {
    using operation = int (*)(int);
    const operation predicates[] = {
        std::isalnum, std::isalpha, std::isblank, std::iscntrl, std::isdigit, std::isgraph,
        std::islower, std::isprint, std::ispunct, std::isspace, std::isupper, std::isxdigit
    };
    const int examples[] = {'4', 'A', '\t', 127, '0', '!', 'z', ' ', '_', '\n', 'Z', 'f'};
    static_assert(sizeof predicates / sizeof predicates[0] == sizeof examples / sizeof examples[0]);
    for (std::size_t i = 0; i < sizeof examples / sizeof examples[0]; ++i) {
        if (!predicates[i](examples[i]) || predicates[i](EOF) || predicates[i](0xff))
            return 1;
    }
    operation lower = std::tolower;
    operation upper = std::toupper;
    if (lower('D') != 'd' || upper('b') != 'B' || lower(EOF) != EOF || upper(0xff) != 0xff)
        return 2;
    return 0;
}
