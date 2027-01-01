// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#pragma once
#include <cstddef>

struct inventory;
int lookup(inventory &items, int field, std::size_t index);
int dispatch(inventory &items, int field, std::size_t index, int &rejected);
[[noreturn]] void report(int change, const char *message);
