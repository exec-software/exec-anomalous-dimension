// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#pragma once

#include <typeinfo>

struct root {
    virtual int read() const;
};

struct observer {
    virtual int inspect() const;
};

struct branch : root {};
struct left : branch {};
struct right : branch {};
struct repeated : left, right, observer {
    int read() const override { return 42; }
};

// One shared root leads to two distinct instances of the same branch.
struct shared : virtual root {};
struct first : shared {};
struct second : shared {};
struct diamond : first, second, observer {};

// The first path to the shared root is private, the second is public.
struct hidden : private virtual root {};
struct visible : virtual root {};
struct alternate : hidden, visible, observer {};

struct restricted : private branch, observer {
    root *view() { return this; }
};

enum class direction { north, south };

// Only the caller completes record. Neither translation unit defines handle.
struct record;
struct handle;
const std::type_info &record_pointer();
const std::type_info &record_member();
const std::type_info &handle_pointer();
const std::type_info &local_pointer();

// Cross the archive boundary to keep the concrete object opaque to the caller.
root *source(root *value);
observer *side(observer *value);
const std::type_info &describe(const root &value);
const std::type_info &integer_type();
root *archive_local();
