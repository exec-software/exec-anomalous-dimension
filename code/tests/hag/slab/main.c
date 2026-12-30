/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Run only the allocator tests from the archived HAG test suite.
 * Its bundled harness prints a failure, jumps back and keeps running.
 */
#include <unity.h>

void test_memory_arena_init_destroy(void);
void test_memory_slab_init_destroy(void);
void test_memory_slab_invalid_size(void);

int main(void) {
    UNITY_BEGIN();
    RUN_TEST(test_memory_arena_init_destroy);
    RUN_TEST(test_memory_slab_init_destroy);
    RUN_TEST(test_memory_slab_invalid_size);
    return UNITY_END();
}
