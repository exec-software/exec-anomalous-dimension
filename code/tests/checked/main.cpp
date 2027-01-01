// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "requests.hpp"
#include <array>
#include <cstdio>
#include <cstring>
#include <stdexcept>
#include <string>
#include <string_view>
#include <typeinfo>
#include <vector>

struct inventory {
    std::vector<int> quantity{12, 7, 25};
    std::vector<bool> active{false, true, true};
    std::array<int, 3> price{15, 20, 40};
    std::string aisle = "BFC";
    std::string_view zone = "HLM";
};

int lookup(inventory &items, int field, std::size_t index) {
    switch (field) {
    case 'q': return items.quantity.at(index);
    case 'a': return items.active.at(index);
    case 'p': return items.price.at(index);
    case 'c': return items.aisle.at(index);
    case 'z': return items.zone.at(index);
    case 'v':
        items.quantity.reserve(index);
        return int(items.quantity.size());
    case 's':
        items.aisle.reserve(index);
        return int(items.aisle.size());
    case 'd':
        if (!index) throw std::domain_error(std::string("pack size must be positive"));
        return items.quantity.at(0) / int(index);
    default: throw std::invalid_argument("unknown inventory field");
    }
}

static int requests() {
    inventory items;
    int rejected = 0, accepted = 0, total = 0, bounds = 0, lengths = 0, invalid = 0;
    // Each field selector has a one-byte operand. A minus requests the
    // largest possible size, beyond both containers' reservation limits.
    for (int field; (field = std::getchar()) != EOF;) {
        int arg = std::getchar();
        if (arg != '-' && (arg < '0' || arg > '9')) return 10;
        std::size_t index = arg == '-' ? std::size_t(-1) : std::size_t(arg - '0');
        try {
            total += dispatch(items, field, index, rejected);
            ++accepted;
        } catch (const std::out_of_range &error) {
            if (arg != '9' || !*error.what()) return 11;
#ifdef __ANOMALOUS__
            // GNU's formatted diagnostic should identify the bad index and
            // the extent. Leave punctuation and operation spelling free.
            if (!std::strchr(error.what(), '9') || !std::strchr(error.what(), '3') ||
                std::strchr(error.what(), '%')) return 12;
#endif
            ++bounds;
        } catch (const std::length_error &error) {
            if (arg != '-' || !*error.what()) return 13;
            ++lengths;
        } catch (const std::domain_error &error) {
            if (std::strcmp(error.what(), "pack size must be positive")) return 14;
            ++invalid;
        } catch (const std::invalid_argument &error) {
            if (std::strcmp(error.what(), "unknown inventory field")) return 15;
            ++invalid;
        }
        if (std::uncaught_exceptions() || rejected != bounds + lengths + invalid) return 16;
    }
    return std::printf("accepted %d total %d rejected %d (bounds %d length %d invalid %d)\n",
                       accepted, total, rejected, bounds, lengths, invalid) < 0 ? 17 : 0;
}

static int messages() {
    std::logic_error last("none");
    {
        char text[] = "duplicate item";
        std::invalid_argument source(text);
        text[0] = '?';
        std::invalid_argument copy(source);
        last = copy;
    }
    if (std::strcmp(last.what(), "duplicate item")) return 20;

    std::runtime_error retained("none");
    for (int delta = -1; delta <= 1; ++delta) {
        char text[] = "stock outside limits";
        try {
            report(delta, text);
        } catch (const std::runtime_error &error) {
            text[0] = '?';
            const auto &expected = delta < 0 ? typeid(std::underflow_error) :
                                   delta > 0 ? typeid(std::overflow_error) : typeid(std::range_error);
            if (typeid(error) != expected) return 21;
            retained = error;
        }
        const std::exception &base = retained;
        if (std::strcmp(base.what(), "stock outside limits")) return 22;
    }

    // Retain one message at a time while copying more than the whole arena.
    for (int i = 0; i < 129; ++i) {
        const char fill = char('a' + i % 26);
        {
            std::string description(2048, fill);
            description.back() = '!';
            std::runtime_error original(description);
            description.assign("ok");
            description.shrink_to_fit();
            std::runtime_error copy(original);
            retained = copy;
        }
        const char *message = retained.what();
        if (std::strlen(message) != 2048 || message[0] != fill || message[2047] != '!') return 23;
    }
    return std::printf("retained %s and 129 stock reports\n", last.what()) < 0 ? 24 : 0;
}

int main() {
    if (int error = requests()) return error;
    return messages();
}
