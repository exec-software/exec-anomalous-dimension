// Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <iosfwd>

std::ostream &standard_output();

#include <iostream>

std::ostream &standard_output() {
    return std::cout;
}

void write_line(std::ostream &out) {
    out << "values " << false << true << ' ' << -42 << ' '
        << -9223372036854775807LL - 1 << ' ' << 18446744073709551615ULL << std::endl;
}
