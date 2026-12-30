// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <string_view>

int main() {
    const std::string_view word = "abc";
    volatile auto end = word.size();
    return word.at(end);
}
