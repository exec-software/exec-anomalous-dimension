// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <new>
#include <stdexcept>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>

namespace std {
    // One allocation holds the count and a trailing NUL-terminated copy.
    // Each task is single-threaded. Copies during a catch cannot allocate.
    struct __dimension_error_text::storage { size_t references; };

    __dimension_error_text::__dimension_error_text(const char *text) {
        const size_t length = strlen(text);
        if (length >= static_cast<size_t>(-1) - sizeof(storage)) throw bad_alloc();
        void *block = ::operator new(sizeof(storage) + length + 1);
        data = new (block) storage{1};
        memcpy(data + 1, text, length + 1);
    }
    __dimension_error_text::__dimension_error_text(const __dimension_error_text &other) noexcept
        : data(other.data) { ++data->references; }
    void __dimension_error_text::release() noexcept {
        if (!--data->references) ::operator delete(data);
    }
    __dimension_error_text &__dimension_error_text::operator=(const __dimension_error_text &other) noexcept {
        ++other.data->references;
        release();
        data = other.data;
        return *this;
    }
    __dimension_error_text::~__dimension_error_text() { release(); }
    const char *__dimension_error_text::text() const noexcept {
        return reinterpret_cast<const char *>(data + 1);
    }
    const char *logic_error::what() const noexcept { return message.text(); }
    const char *runtime_error::what() const noexcept { return message.text(); }

    [[noreturn]] void __throw_bad_alloc() { throw bad_alloc(); }
    [[noreturn]] void __throw_bad_array_new_length() { throw bad_array_new_length(); }
    [[noreturn]] void __throw_invalid_argument(const char *text) { throw invalid_argument(text); }
    [[noreturn]] void __throw_length_error(const char *text) { throw length_error(text); }
    [[noreturn]] void __throw_logic_error(const char *text) { throw logic_error(text); }
    [[noreturn]] void __throw_out_of_range(const char *text) { throw out_of_range(text); }
    [[noreturn]] void __throw_runtime_error(const char *text) { throw runtime_error(text); }
    [[noreturn]] void __throw_overflow_error(const char *text) { throw overflow_error(text); }

    [[noreturn]] void __throw_out_of_range_fmt(const char *format, ...) {
        // The GNU 13/14 range diagnostics contain one operation name and
        // two size_t values. Keep a meaningful fallback on format failure.
        char message[256];
        va_list args;
        va_start(args, format);
        const int count = vsnprintf(message, sizeof(message), format, args);
        va_end(args);
        throw out_of_range(count < 0 || count >= int(sizeof(message)) ? "out of range" : message);
    }
}
