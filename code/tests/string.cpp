// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <string>
#include <string_view>
#include <utility>
#include <vector>
#include <stdio.h>

static int check(int cycle) {
    // Start inside GNU's short string and grow across the allocation
    // boundary while appending a range that aliases the original buffer.
    std::string key("left\0right", 10);
    const auto initial = key.capacity();
    key.append(key.data(), key.size());
    if (key.capacity() <= initial || key.size() != 20 || key.c_str()[20] != '\0')
        return 1;
    std::string_view view = key;
    if (view.substr(5, 9) != "rightleft" || view.find('\0', 5) != 14)
        return 2;
    std::string copy = key;
    copy.at(5) = 'R';
    std::string moved = std::move(copy);
    copy.assign("again");
    if (key[5] != 'r' || moved[5] != 'R' || moved.size() != key.size() || copy != "again")
        return 3;

    // Relocate both inline and allocated strings as the vector grows.
    std::vector<std::string> rows;
    rows.emplace_back("row");
    rows.push_back(std::move(moved));
    rows.push_back(key.substr(0, 10));
    rows.push_back(std::to_string(-9223372036854775807LL - 1));
    rows.push_back(std::to_string(18446744073709551615ULL));
    if (rows.front() != "row" || rows[1][5] != 'R' || rows[2] != std::string_view("left\0right", 10)
        || rows[3] != "-9223372036854775808" || rows.back() != "18446744073709551615")
        return 4;

    using namespace std::string_literals;
    if (rows[2] != "left\0right"s)
        return 11;
    std::string label = rows.front();
    label += '=';
    label.append(std::to_string(cycle));
    label.insert(0, "raw:");
    label.replace(0, 3, "index");
    if (label.find("index:row=") != 0 || label.back() != '0' + cycle % 10)
        return 5;
#if __cplusplus >= 202002L
    if (!label.starts_with("index:") || !rows[3].ends_with("5808"))
        return 6;
#endif
#if __cplusplus > 202002L
    if (!label.contains("row="))
        return 7;
    label.resize_and_overwrite(33, [](char *p, std::size_t n) {
        for (std::size_t i = 0; i < n; ++i)
            p[i] = 'a' + i % 26;
        return n - 1;
    });
    if (label.size() != 32 || label.back() != 'f' || label.c_str()[32])
        return 12;
#endif
    rows.erase(rows.begin() + 1);
    return rows.size() == 4 && rows[1].size() == 10 && rows[1][4] == '\0' ? 0 : 8;
}

int main() {
    constexpr int cycles = 25;
    for (int i = 0; i < cycles; ++i) {
        if (int error = check(i))
            return error;
        // Request three quarters of the large arena after all temporary
        // owners have died. Repeated allocations must reuse their storage.
        std::string block(12287, static_cast<char>('a' + i));
        if (block.at(6144) != 'a' + i || block.back() != block.front() || block.c_str()[12287])
            return 9;
    }
    std::string message = std::to_string(cycles);
    message += " string cycles passed";
    return puts(message.c_str()) < 0 ? 10 : 0;
}
