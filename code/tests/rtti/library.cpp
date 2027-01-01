// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "types.hpp"

int root::read() const { return 7; }
int observer::inspect() const { return 19; }
root *source(root *value) { return value; }
observer *side(observer *value) { return value; }
const std::type_info &describe(const root &value) { return typeid(value); }
const std::type_info &integer_type() { return typeid(const int &); }

namespace {
struct local : root {};
}

root *archive_local() {
    static local value;
    return &value;
}
