/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#pragma once
namespace std {
template<typename T> T __libcpp_atomic_add(T *value, T amount) {
    return __atomic_add_fetch(value, amount, __ATOMIC_SEQ_CST);
}
}
