// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <vector>
#include <string>
#include <stdio.h>

int main() {
    std::vector<std::string> rows;
    rows.emplace_back("checked");
    auto &value = rows.front();
    switch (getchar()) {
    case 'a':
        value.append(16384, 'x');
        break;
    case 'l':
        value.reserve(value.max_size() + 1);
        break;
    default:
        // The terminator is readable with operator[], but not with at().
        return value.at(value.size());
    }
    return 1;
}
