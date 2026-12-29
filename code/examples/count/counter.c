/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "counter.h"
#include <ctype.h>

void count_block(struct counts *total, const unsigned char *data, size_t length) {
    // A word can span multiple reads. Only its first byte increments the count.
    for (size_t i = 0; i < length; ++i) {
        bool text = !isspace(data[i]);
        total->words += text && !total->in_word;
        total->in_word = text;
        total->lines += data[i] == '\n';
        ++total->bytes;
    }
}
