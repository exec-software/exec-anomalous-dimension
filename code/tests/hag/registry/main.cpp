// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <hag/driver/driver_interface.h>
#include <hag/utils/platform.h>
#include <cstdio>

static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__);

// This task is single-threaded. Check the registry's lock discipline
// without providing an operating-system mutex or touching a device.
struct HagMutex_T {
    bool created, held, error;
};
static HagMutex_T guard;

HagMutex hagPlatformMutexCreate() {
    if (guard.created)
        guard.error = true;
    guard.created = true;
    return &guard;
}

void hagPlatformMutexLock(HagMutex mutex) {
    if (mutex != &guard || !guard.created || guard.held)
        guard.error = true;
    guard.held = true;
}

void hagPlatformMutexUnlock(HagMutex mutex) {
    if (mutex != &guard || !guard.held)
        guard.error = true;
    guard.held = false;
}

static uint16_t record[4];
static unsigned calls;

// The minor is a label passed through the registry's descriptor field.
// These probes only score captured metadata. A failed high score must lose.
template<unsigned vendor, int points, HagResult result = HAG_SUCCESS>
static HagResult probe(int minor, uint32_t id, uint32_t device, int *score) {
    ++calls;
    if (!guard.held || minor != record[0] || id != record[1] || device != record[2])
        guard.error = true;
    *score = (!vendor || id == vendor) ? points : HAG_DRIVER_SCORE_NONE;
    return result;
}

// Store just the callbacks in the image. Most fields in each
// persistent operations table remain zero for these probes.
constinit decltype(HagDriverOps::probe) hagProbes[] = {
    nullptr,
    probe<0, HAG_DRIVER_SCORE_BEST, HAG_ERROR_DRIVER_ERROR>,
    probe<0, HAG_DRIVER_SCORE_LOW>,
    probe<HAG_VENDOR_AMD, HAG_DRIVER_SCORE_GOOD>,
    probe<HAG_VENDOR_INTEL, HAG_DRIVER_SCORE_GOOD>,
    probe<0, HAG_DRIVER_SCORE_BEST>
};

int main() {
    std::FILE *input = stdin;
    if (!input || std::fread(record, 1, sizeof record, input) != 6 ||
        !std::feof(input) || std::ferror(input) || record[0] < 128 || record[0] > 191 ||
        !record[1] || record[1] == UINT16_MAX)
        return 2;

    const HagDriverRegistration **entries = nullptr;
    const HagDriverRegistration invalid{};
    hagDriverRegister(nullptr);
    hagDriverRegister(&invalid);
    if (guard.created || hagDriverGetAll(&entries) || hagDriverFind(-1, 0, 0))
        return 3;

    static HagDriverOps ops[6];
    for (unsigned i = 0; i < 6; ++i)
        ops[i].probe = hagProbes[i];
    static const HagDriverRegistration drivers[] = {
        {"unavailable", ops, 0},
        {"failed", ops + 1, 0},
        {"HAG registry selected fallback", ops + 2, 0},
        {"HAG registry selected AMD", ops + 3, 0},
        {"HAG registry selected Intel", ops + 4, 0},
        {"late tie", ops + 2, 100},
        {"over capacity", ops + 5, 100}
    };
    for (unsigned i = 0; i < 6; ++i)
        hagDriverRegister(&drivers[i]);
    for (unsigned i = 6; i < 16; ++i)
        hagDriverRegister(&drivers[0]);
    hagDriverRegister(&drivers[6]);
    if (hagDriverGetAll(&entries) != 16 || !entries || entries[15] != drivers)
        return 4;

    auto best = hagDriverFind(record[0], record[1], record[2]);
    unsigned expected = record[1] == HAG_VENDOR_AMD ? 3 : record[1] == HAG_VENDOR_INTEL ? 4 : 2;
    if (guard.error || guard.held || calls != 5 || best != &drivers[expected])
        return 5;
    return std::puts(best->name) < 0 ? 6 : 0;
}
