// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <memory>
#include <stdint.h>
#include <stdio.h>
#include <vector>

#if __cplusplus >= 202002L
static_assert([] {
    std::vector<int> numbers{1, 2, 2, 3};
    return std::erase(numbers, 2) == 2 && numbers.size() == 2 && numbers.back() == 3;
}());
#endif

struct alignas(64) item {
    static inline int live;
    unsigned value;
    explicit item(unsigned n) : value(n) { ++live; }
    item(item &&other) noexcept : value(other.value) { ++live; }
    item &operator=(item &&other) noexcept {
        value = other.value;
        return *this;
    }
    ~item() { --live; }
};

static int check() {
    std::vector<int> numbers;
    for (int i = 0; i < 1024; ++i)
        numbers.push_back(i);
    if (numbers.size() != 1024 || numbers.at(600) != 600)
        return 1;
    numbers.erase(numbers.begin() + 1, numbers.begin() + 256);
    if (numbers[1] != 256)
        return 2;
    numbers.resize(1000);
    if (numbers.back() != 0)
        return 3;
    const auto copy = numbers;
    if (numbers != copy)
        return 4;

    std::vector<item> records;
    for (unsigned i = 0; i < 16; ++i)
        records.emplace_back(i + 5);
    if (reinterpret_cast<uintptr_t>(records.data()) % 64 || item::live != 16)
        return 5;
    records.erase(records.begin() + 2);
    if (records[2].value != 8 || item::live != 15)
        return 6;

    std::vector<bool> bits(300, true);
    bits[100] = false;
    std::vector<std::unique_ptr<int[]>> rows;
    for (int i = 0; i < 4; ++i)
        rows.push_back(std::make_unique<int[]>(32));
    rows[3][5] = bits[243];
    if (rows[3][5] != 1 || rows[2][5] != 0 || bits.at(100))
        return 7;
#if __cplusplus >= 202002L
    auto scratch = std::make_unique_for_overwrite<int[]>(2);
    scratch[0] = 5;
    auto unused = [index = std::make_unique<int>(scratch[0])](const auto &row) { return !row[*index]; };
    if (std::erase_if(rows, std::move(unused)) != 3 || rows.size() != 1 || rows[0][5] != 1 ||
        std::erase(bits, false) != 1 || bits.size() != 299)
        return 10;
#endif
    return 0;
}

int main() {
    // Run all cases in one arena. Leaked allocations must exhaust it.
    for (int i = 0; i < 25; ++i) {
        if (int result = check())
            return result;
        if (item::live)
            return 8;
    }
    return puts("25 vector cycles passed") < 0 ? 9 : 0;
}
