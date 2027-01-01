// Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <deque>
#include <cstdio>
#include <utility>
#ifdef __cpp_exceptions
#include <stdexcept>
#endif

struct discard {
    discard() = default;
    discard(discard &&) = default;
    discard(const discard &) = delete;
    bool operator()(int n) const { return n % 7 == 4 || n % 11 == 2; }
};

int main() {
    unsigned long long checksum = 0;
    unsigned caught = 0;
    // Rebuild well over 256 KiB of elements in one task. A leak of the
    // deque blocks or a failed map resize must not pass as a fresh launch.
    for (int round = 0; round < 24; ++round) {
        std::deque<int> source;
        for (int i = 0; i < 2048; ++i) {
            source.push_front(2047 - i);
            source.push_back(2048 + i);
        }
        for (int i = 0; i < 257; ++i)
            source.pop_front();
        for (int i = 0; i < 191; ++i)
            source.pop_back();
        auto copy = source;
        auto values = std::move(copy);
        values.insert(values.begin() + 521, 178, -1);
        values.insert(values.end() - 333, 91, -1);
        if (values[521] != -1 || values[699] != 778 || source[521] != 778 ||
            std::erase(values, -1) != 269 || values != source)
            return 1;
        if (std::erase_if(values, discard{}) != 804 || values.size() != 2844 ||
            values.front() != 257 || values.back() != 3904 || values.at(511) != 911)
            return 2;
#ifdef __cpp_exceptions
        try {
            (void)values.at(values.size());
            return 3;
        } catch (const std::out_of_range &) {
            ++caught;
        }
#endif
        for (std::size_t i = 0; i < values.size(); ++i)
            checksum += (i + 1) * values[i];
        values.resize(100);
        values.resize(2000, round);
        if (values.front() != 257 || values[100] != round || values.back() != round)
            return 4;
        values.clear();
        values.push_front(round);
        values.push_back(-1);
        if (values.size() != 2 || values.front() != round || values.back() != -1)
            return 5;
    }
    return std::printf("24 deque rounds, checksum %llu, caught %u\n", checksum, caught) < 0;
}
