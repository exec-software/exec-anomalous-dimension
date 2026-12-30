// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// A linkable vessel entry. The OS grants the console separately at admission.
#include <anomalous.rite/vessel.h>
#include <string.h>

int32_t anomalous_main() {
    const auto host = anomalous_rite_vessel_host();
    anomalous_rite_scope scope{};
    anomalous_rite rite{};
    if (anomalous_rite_open(&scope, &host, &rite) != ANOMALOUS_OK)
        return 1;

    constexpr char greeting[] = "Hello from C++";
    const auto count = strlen(greeting);
    const auto written = anomalous_call_console_write(rite, greeting, count + 1);
    anomalous_rite_close(rite);
    return written.status == ANOMALOUS_OK && written.value == static_cast<int64_t>(count) ? 0 : 2;
}
