// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdlib>

extern "C" int cpp_reader() {
    // The extra digit changes the binary32 result but disappears if the
    // conversion first rounds to binary64.
    const char *text = "1.0000000596046447753906250001s";
    char *end = nullptr;
    if (std::strtof(text, &end) != 0x1.000002p0f || *end != 's')
        return 1;
    if (std::strtod(text, &end) != 0x1.000001p0 || *end != 's')
        return 2;
    return std::atof(" -0X1.8p+2!") == -6.0 ? 0 : 3;
}
