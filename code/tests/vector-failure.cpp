// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <vector>
#include <stdio.h>

int main() {
    std::vector<int> values;
    switch (getchar()) {
    case 'a':
        values.reserve(16384 / sizeof(int) + 1);
        break;
    case 'l':
        values.reserve(values.max_size() + 1);
        break;
    default:
        return values.at(0);
    }
    return 1;
}
