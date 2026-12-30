/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int cpp_reader(void);

static int show(const char *label, const char *text) {
    char *end64, *end32;
    errno = EDOM;
    double wide = strtod(text, &end64);
    int error64 = errno;
    errno = EDOM;
    float narrow = strtof(text, &end32);
    int error32 = errno;
    uint64_t bits64;
    uint32_t bits32;
    memcpy(&bits64, &wide, sizeof bits64);
    memcpy(&bits32, &narrow, sizeof bits32);
    return printf("%s %016lx %zu %d %08x %zu %d\n", label, bits64, (size_t)(end64 - text), error64,
                  bits32, (size_t)(end32 - text), error32) < 0;
}

int main(void) {
    int result = cpp_reader();
    if (result)
        return result;
    static char long_input[1600];
    const char *half = "1.00000000000000011102230246251565404236316680908203125";
    size_t n = strlen(half);
    memcpy(long_input, half, n);
    memset(long_input + n, '0', 1500);
    memcpy(long_input + n + 1500, "1!", 3);
    return show("decimal", "\n\t -12.5e+3km") || show("hex", "0x.8p-148x") ||
           show("negative", "-0.0") || show("tie", "0x1.00000000000008p0") ||
           show("sticky", long_input) || show("subnormal", "0x1p-1074") ||
           show("tiny", "-7e-390") || show("huge", "1e400") ||
           show("infinity", "+INfinity!") || show("nan", "nan(tag_42)") ||
           show("incomplete", "70E-") || show("invalid", " \t.+7");
}
