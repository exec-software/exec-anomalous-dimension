// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <binding_reference.hpp>
#include <cstdio>

// Classify NIL scalar, binding cell and reference types supplied on the CLI.
int main(int argc, char **argv) {
    if (argc < 2)
        return 2;
    bool rejected = false;
    for (int i = 1; i < argc; ++i) {
        const std::string raw(argv[i]);
        const auto type = ny::compact_binding_type(raw);
        if (raw != argv[i]) // The by-value erase must leave its source intact.
            return 3;
        if (auto value = ny::binding_reference_value_type(type))
            std::printf("reference %s\n", value->c_str());
        else if (auto cell = ny::binding_cell_value_type(type))
            std::printf("cell %s\n", cell->c_str());
        else if (ny::is_binding_scalar_type(type))
            std::printf("scalar %s\n", type.c_str());
        else {
            std::puts(ny::contains_binding_cell_type(type) ? "invalid binding" : "unknown type");
            rejected = true;
        }
    }
    return rejected ? 1 : 0;
}
