// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>
#include <string>

extern int sequence;

struct record {
    std::string title;

    explicit record(const char *name) : title(name) {
        std::printf("open %d %s\n", ++sequence, title.c_str());
        // An exit from this constructor must destroy only completed objects.
        if (std::getenv("STOP"))
            std::exit(21);
    }
    ~record() { std::printf("close %s\n", title.c_str()); }
};

static record global("archive");

const char *open_cache() {
    static record cache("heap-backed local cache");
    return cache.title.c_str();
}
