// Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <string>
#include <string_view>
#include <ostream>
#include <iostream>
#include <cstdio>

std::ostream &standard_output();
void write_line(std::ostream &);

int main() {
    auto &out = standard_output();
    if (&out != &std::cout || !out.good() || !std::cerr || !std::clog)
        return 1;
    // Keep each task within the 15-record console budget.
    if (std::getchar() == 'n') {
        write_line(out);
        out.put('!').write("four?", 4) << '\n' << std::flush;
        return !out;
    }
    char name[] = "ordinary ";
    out << name << std::string(24, 'x') << ' ' << std::string_view("trim!", 4) << '\n';
    out << std::string(511, 'a') << std::endl;
    if (!out.good())
        return 2;
#ifdef __ANOMALOUS__
    // Exercise whole-record refusal, the sticky C++ state and the independent
    // C indicator. None of the refused or suppressed bytes should be emitted.
    out << std::string("x\0ignored", 9);
    if (!std::cout.bad() || out || !std::ferror(stdout))
        return 3;
    write_line(std::cout);
    std::clearerr(stdout);
    if (!out.fail())
        return 4;
    out.clear();
    out << std::string(512, 'b');
    if (!out.bad())
        return 5;
    out.clear();
    out.write("short", -1);
    if (!out.fail())
        return 6;
    out.clear();
    out.write("\xc3", 1);
    if (!out.bad())
        return 7;
    std::clearerr(stdout);
#endif
    std::cerr << "diagnostic" << std::endl;
    std::clog << "log" << std::endl;
    if (!std::cerr.good() || !std::clog.good())
        return 8;
    out.clear();
    out << "resumed" << std::endl;
    if (!out)
        return 9;
#ifdef __ANOMALOUS__
    if (std::fclose(stdout) != 0 || out.flush())
        return 10;
#endif
    return 0;
}
