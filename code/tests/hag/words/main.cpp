// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Count ASCII words from stdin. Show the ten most frequent, breaking ties
// alphabetically. A snapshot holds at most 65536 bytes, so unsigned counts fit.
#include <hag/memory/allocator.h>
#include <cctype>
#include <cstdio>
#include <cstring>
#include <new>

struct word {
    unsigned count;
    char text[44];
};

constexpr unsigned max_words = 256;
constexpr unsigned buckets = 2 * max_words;
static word *table[buckets];

static int summarize(HagArenaAllocator &arena) {
    unsigned total = 0, distinct = 0;
    char text[sizeof(word::text)];
    unsigned length = 0, index = 0;
    for (;;) {
        const int ch = std::getchar();
        if (ch == EOF && std::ferror(stdin))
            return 1;
        if (std::isalnum(ch)) {
            if (length == sizeof text - 1) {
                std::fputs("Word exceeds 43 characters.\n", stderr);
                return 2;
            }
            text[length++] = static_cast<char>(std::tolower(ch));
            index = (index * 33 + text[length - 1]) % buckets;
            continue;
        }
        if (length) {
            text[length] = 0;
            // The table stays at most half full. An empty bucket always
            // ends the search, even when many keys have the same hash.
            while (table[index] && std::strcmp(table[index]->text, text))
                index = (index + 1) % buckets;
            if (!table[index]) {
                if (distinct == max_words) {
                    std::fputs("More than 256 distinct words.\n", stderr);
                    return 3;
                }
                void *slot = hagArenaAlloc(&arena, sizeof(word));
                if (!slot)
                    return 4;
                table[index] = new (slot) word{};
                std::memcpy(table[index]->text, text, length + 1);
                ++distinct;
            }
            ++table[index]->count;
            ++total;
            length = index = 0;
        }
        if (ch == EOF)
            break;
    }

    // Insertion into a short list bounds both stack use and console writes.
    word *best[10]{};
    for (auto *item : table) {
        for (auto &current : best) {
            if (!item)
                break;
            if (!current || item->count > current->count ||
                (item->count == current->count && std::strcmp(item->text, current->text) < 0)) {
                auto *next = current;
                current = item;
                item = next;
            }
        }
    }
    if (std::printf("%u words, %u distinct\n", total, distinct) < 0)
        return 5;
    for (auto *item : best)
        if (item && std::printf("%u  %s\n", item->count, item->text) < 0)
            return 5;
    return 0;
}

int main() {
    // Each 48-byte word occupies three 16-byte slots on x86-64.
    static_assert(sizeof(word) == 48);
    HagArenaAllocator arena;
    if (hagArenaInit(&arena, max_words * sizeof(word)))
        return 4;
    const int result = summarize(arena);
    hagArenaDestroy(&arena);
    return result;
}
