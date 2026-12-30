// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Compile twice. Only plain integers and pointers cross the C boundary.
// Prefix guest symbols before linking to keep the two libraries separate.
#include <charconv>

#define INTEGER_TYPES(X)             \
    X(c, char)                       \
    X(sc, signed char)               \
    X(uc, unsigned char)             \
    X(s, short)                      \
    X(us, unsigned short)            \
    X(i, int)                        \
    X(ui, unsigned int)              \
    X(l, long)                       \
    X(ul, unsigned long)             \
    X(ll, long long)                 \
    X(ull, unsigned long long)

// std::errc values need not share an underlying numerical representation.
static int status(std::errc ec) {
    if (ec == std::errc{}) return 0;
    if (ec == std::errc::invalid_argument) return 1;
    if (ec == std::errc::result_out_of_range) return 2;
    if (ec == std::errc::value_too_large) return 3;
    return -1;
}

#if !__STDC_HOSTED__
#define BRIDGE(tag, T)                                                                    \
    extern "C" int parse_##tag(const char *first, const char **last, T *value, int base) { \
        auto result = std::from_chars(first, *last, *value, base);                         \
        *last = result.ptr;                                                               \
        return status(result.ec);                                                         \
    }                                                                                     \
    extern "C" int print_##tag(char *first, char **last, T value, int base) {               \
        auto result = std::to_chars(first, *last, value, base);                            \
        *last = result.ptr;                                                               \
        return status(result.ec);                                                         \
    }
INTEGER_TYPES(BRIDGE)
#else
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <limits>
#include <string>
#include <string_view>
#include <sys/mman.h>
#include <unistd.h>

#define DECLARE(tag, T)                                                              \
    extern "C" int guest_parse_##tag(const char *, const char **, T *, int);         \
    extern "C" int guest_print_##tag(char *, char **, T, int);
INTEGER_TYPES(DECLARE)

static unsigned reads, writes;
static unsigned long long next() {
    static unsigned long long state = 0xaed5eec9;
    state = state * 6364136223846793005ULL + 1442695040888963407ULL;
    return state;
}

// Increment the magnitude in text, including one past ULLONG_MAX in any base.
static std::string beyond(std::string text, int base) {
    constexpr std::string_view digits = "0123456789abcdefghijklmnopqrstuvwxyz";
    size_t first = text.front() == '-';
    for (size_t i = text.size(); i > first; --i) {
        auto digit = (digits.find(text[i - 1]) + 1) % base;
        text[i - 1] = digits[digit];
        if (digit)
            return text;
    }
    text.insert(first, 1, '1');
    return text;
}

template<class T>
static void compare(const char *name, char *limit,
                    int (*parse)(const char *, const char **, T *, int),
                    int (*print)(char *, char **, T, int)) {
    using limits = std::numeric_limits<T>;
    using namespace std::literals;
    for (int base = 2; base <= 36; ++base) {
        // No trailing NUL. Reading even one byte past last hits a guard.
        auto read = [&](std::string_view text) {
            ++reads;
            char *first = limit - text.size();
            if (!text.empty())
                std::memcpy(first, text.data(), text.size());
            T expected = 57, actual = 57;
            auto ref = std::from_chars(first, limit, expected, base);
            const char *end = limit;
            int ec = parse(first, &end, &actual, base);
            if (ec != status(ref.ec) || end != ref.ptr || actual != expected) {
                std::fprintf(stderr, "from_chars mismatch #%u (%s, base %d, %zu bytes): ",
                             reads, name, base, text.size());
                for (unsigned char ch : text)
                    std::fprintf(stderr, "%02x", static_cast<unsigned>(ch));
                std::fprintf(stderr, "\n");
                std::exit(1);
            }
        };
        auto write = [&](T value) {
            char buffer[70];
            auto result = std::to_chars(buffer, buffer + sizeof buffer, value, base);
            if (result.ec != std::errc{})
                std::exit(2);
            size_t size = result.ptr - buffer;
            for (size_t cap : {size_t{0}, size - 1, size, size + 1}) {
                ++writes;
                char reference[70], out[72];
                std::memset(out, '~', sizeof out);
                auto ref = std::to_chars(reference, reference + cap, value, base);
                char *first = out + 1, *end = first + cap;
                int ec = print(first, &end, value, base);
                // On failure the bytes inside the supplied range are unspecified.
                if (ec != status(ref.ec) || end != first + (ref.ptr - reference) ||
                    out[0] != '~' || first[cap] != '~' ||
                    (!ec && (std::memcmp(first, reference, size) || first[size] != '~'))) {
                    std::fprintf(stderr, "to_chars mismatch #%u (%s, base %d, %zu bytes, %.*s)\n",
                                 writes, name, base, cap, static_cast<int>(size), buffer);
                    std::exit(1);
                }
            }
            read({buffer, size});
            return std::string(buffer, size);
        };
        for (auto text : {""sv, "-"sv, "+"sv, "+1"sv, " 21"sv, "\t1"sv, "-0"sv, "-1"sv,
                          "--1"sv, "0xFF"sv, "0B11"sv, "-0X10"sv, "0o70"sv, "Zz"sv, "9aA"sv,
                          "1'0"sv, "0_1"sv, "101\0x"sv, "\x80"sv, "1\xff"sv})
            read(text);
        read(beyond(write(limits::max()), base) + "000!");
        read(beyond(write(limits::max()), base));
        if constexpr (limits::is_signed)
            read(beyond(write(limits::min()), base));
        write(0);
        write(1);
        write(static_cast<T>(-1));
        write(static_cast<T>(limits::max() - 1));
        write(static_cast<T>(limits::min() + 1));
        read(std::string(160, '0') + "1!");
        for (unsigned sample = 0; sample < 128; ++sample) {
            auto text = write(static_cast<T>(next()));
            for (char &ch : text)
                if (ch >= 'a' && ch <= 'z' && (next() >> 63))
                    ch -= 'a' - 'A';
            read(text + "!");
            read(text + std::string((next() >> 32) % 90, '1') + "@");
        }
    }
}

int main() {
    long page = sysconf(_SC_PAGESIZE);
    if (page < 256)
        return 2;
    auto mem = static_cast<char *>(mmap(nullptr, 2 * page, PROT_READ | PROT_WRITE,
                                         MAP_PRIVATE | MAP_ANONYMOUS, -1, 0));
    if (mem == MAP_FAILED || mprotect(mem + page, page, PROT_NONE))
        return 3;
#define RUN(tag, T) compare<T>(#T, mem + page, guest_parse_##tag, guest_print_##tag);
    INTEGER_TYPES(RUN)
    munmap(mem, 2 * page);
    std::printf("%u from_chars and %u to_chars cases matched GNU C++ across 11 types and 35 bases.\n",
                reads, writes);
}
#endif
