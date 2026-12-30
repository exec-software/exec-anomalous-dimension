/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#ifndef ANOMALOUS_EXAMPLE_COUNTER_H
#define ANOMALOUS_EXAMPLE_COUNTER_H

#include <stddef.h>

struct counts {
    unsigned lines, words, bytes;
    int in_word;
};

#ifdef __cplusplus
extern "C"
#endif
void count_block(struct counts *total, const unsigned char *data, size_t length);

#endif
