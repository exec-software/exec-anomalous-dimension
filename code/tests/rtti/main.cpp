// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "types.hpp"
#include <cstdio>
#include <cstring>

#ifndef __cpp_rtti
#error Enable RTTI for both translation units
#endif
#if defined(__ANOMALOUS__) && defined(__cpp_exceptions)
#error RTTI should not enable exceptions
#endif

namespace {
struct local : root {};
}

struct record { int value; };

static bool same(const std::type_info &a, const std::type_info &b) {
    return a == b && !a.before(b) && !b.before(a) && a.hash_code() == b.hash_code()
        && std::strcmp(a.name(), b.name()) == 0;
}

static int records() {
    if (!same(typeid(int), integer_type()))
        return 10;
    // Incomplete pointees can produce separate descriptors for one type.
    if (!same(typeid(record *), record_pointer()))
        return 16;
    if (!same(typeid(int record::*), record_member()))
        return 17;
    if (!same(typeid(handle *), handle_pointer()))
        return 18;
    const std::type_info *types[] = {
        &typeid(void), &typeid(int), &typeid(float), &typeid(double), &typeid(direction),
        &typeid(int *), &typeid(const int *), &typeid(root *), &typeid(root), &typeid(branch)
    };
    for (auto a : types) {
        if (!a->name()[0] || !same(*a, *a))
            return 11;
        for (auto b : types)
            if (a != b && (*a == *b || a->before(*b) == b->before(*a)))
                return 12;
    }
    root *other = archive_local();
    if (!same(typeid(*other), describe(*other)))
        return 13;
    // Clang 18 with Linux libstdc++ compares these local types by name.
    // GCC and the target distinguish their translation-unit identities.
#if defined(__ANOMALOUS__) || !defined(__clang__)
    const auto &mine = typeid(local);
    const auto &theirs = describe(*other);
    if (mine == theirs || mine.before(theirs) == theirs.before(mine) || dynamic_cast<local *>(other))
        return 14;
    const auto &a = typeid(local *);
    const auto &b = local_pointer();
    if (a == b || a.before(b) == b.before(a))
        return 19;
#endif
    return std::printf("types %s %s %s %s\n", typeid(int).name(), typeid(const int *).name(),
                       typeid(direction).name(), typeid(root).name()) < 0 ? 15 : 0;
}

static int nonvirtual() {
    repeated object;
    auto *a = static_cast<left *>(&object);
    auto *b = static_cast<right *>(&object);
    root *x = source(a), *y = source(b);
    observer *watch = side(&object);
    if (x == y || dynamic_cast<branch *>(x) != a || dynamic_cast<branch *>(y) != b)
        return 20;
    if (dynamic_cast<repeated *>(x) != &object || &dynamic_cast<repeated &>(*y) != &object ||
        dynamic_cast<left *>(y) != a || dynamic_cast<right *>(x) != b)
        return 21;
    if (dynamic_cast<void *>(watch) != &object || dynamic_cast<void *>(y) != &object ||
        dynamic_cast<observer *>(y) != watch || dynamic_cast<left *>(watch) != a)
        return 22;
    if (dynamic_cast<root *>(watch) || dynamic_cast<branch *>(watch) ||
        dynamic_cast<diamond *>(x) || dynamic_cast<left *>(source(nullptr)))
        return 23;
    if (!same(describe(*x), typeid(repeated)) || !same(typeid(*y), typeid(*watch)))
        return 24;
    return std::printf("repeated %s %d %d\n", typeid(*x).name(), y->read(), watch->inspect()) < 0 ? 25 : 0;
}

static int virtual_bases() {
    diamond object;
    root *common = source(&object);
    auto *watch = side(&object);
    if (dynamic_cast<diamond *>(common) != &object || dynamic_cast<root *>(watch) != common ||
        dynamic_cast<first *>(common) != &object || dynamic_cast<second *>(common) != &object)
        return 30;
    if (dynamic_cast<shared *>(common) || dynamic_cast<shared *>(watch))
        return 31;
    if (dynamic_cast<void *>(common) != &object || !same(describe(*common), typeid(diamond)))
        return 32;

    alternate both;
    common = source(static_cast<visible *>(&both));
    if (dynamic_cast<alternate *>(common) != &both || dynamic_cast<root *>(side(&both)) != common ||
        dynamic_cast<hidden *>(common) != &both || dynamic_cast<visible *>(common) != &both)
        return 33;
    return std::printf("virtual %s %s\n", typeid(*watch).name(), typeid(*common).name()) < 0 ? 34 : 0;
}

static int access() {
    restricted object;
    auto *watch = side(&object);
    root *inside = source(object.view());
    // The root is public in branch even though branch is private in
    // restricted. Only the downcast within that branch may succeed.
    if (!dynamic_cast<branch *>(inside) || dynamic_cast<restricted *>(inside) ||
        dynamic_cast<observer *>(inside) || dynamic_cast<branch *>(watch) || dynamic_cast<root *>(watch))
        return 40;
    if (dynamic_cast<void *>(inside) != &object || !same(typeid(*inside), typeid(restricted)))
        return 41;
    return std::printf("private %s\n", typeid(*inside).name()) < 0 ? 42 : 0;
}

static int failure(int mode) {
#ifdef __cpp_exceptions
    try {
#endif
        root base;
        root *value = source(mode == 'c' ? &base : nullptr);
        if (mode == 'c')
            return dynamic_cast<left &>(*value).read();
        return typeid(*value).name()[0];
#ifdef __cpp_exceptions
    } catch (const std::bad_cast &) {
        return std::printf("C++ bad_cast") < 0 ? 51 : 70;
    } catch (const std::bad_typeid &) {
        return std::printf("C++ bad_typeid") < 0 ? 52 : 70;
    }
#endif
}

int main() {
    int mode = std::getchar();
    if (mode == 'c' || mode == 't')
        return failure(mode);
    if (int error = records()) return error;
    if (int error = nonvirtual()) return error;
    if (int error = virtual_bases()) return error;
    return access();
}
