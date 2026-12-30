// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>
#include <cstring>

extern "C" int delta(std::FILE *, std::FILE *, unsigned *, unsigned *);

static const char *program, *label, *error;
static unsigned changed, total;

// Both argument storage and the task environment must outlive main.
static void report() {
    const char *run = std::getenv("RUN");
    if (error)
        std::printf("%s [%s] %s\n", program, run ? run : "local", error);
    else
        std::printf("%s [%s] %s %u of %u bytes differ\n", program, run ? run : "local",
                    label ? label : "binary", changed, total);
}

static std::FILE *open_input(const char *name) {
    return std::strcmp(name, "-") ? std::fopen(name, "rb") : stdin;
}

int main(int argc, char **argv) {
    if (argc < 1 || !argv || !argv[0] || argv[argc] || std::strcmp(argv[0], "delta"))
        return 10;
    argv[0][0] = 'D';
    program = argv[0];
    if (std::atexit(report))
        return 11;
    if (argc == 5 && !std::strcmp(argv[1], "--label")) {
        if (argv[2][0] >= 'a' && argv[2][0] <= 'z')
            argv[2][0] -= 'a' - 'A';
        label = argv[2];
    } else if (argc != 3) {
        error = "usage: delta [--label TEXT] LEFT RIGHT";
        return 2;
    }
    auto *left = open_input(argv[argc - 2]);
    auto *right = open_input(argv[argc - 1]);
    int status = 2;
    if (left && right) {
        status = delta(left, right, &changed, &total);
        if (status == 2)
            error = "invalid tolerance or read error";
    } else {
        error = "missing input";
    }
    if (left && left != stdin)
        std::fclose(left);
    if (right && right != stdin)
        std::fclose(right);
    return status;
}
