/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Local example. Only the console is supplied, by the C standard library.
 */
#include <anomalous.rite/open.h>
#include <stdio.h>

static int64_t local_write(const char *message) {
    int count = printf("%s", message);
    return count < 0 ? -2 : count;
}

int main(void) {
    const anomalous_rite_host host = {.console_write = local_write};
    anomalous_rite_scope scope = {0};
    anomalous_rite rite;
    if (anomalous_rite_open(&scope, &host, &rite) != ANOMALOUS_OK)
        return 1;

    const char greeting[] = "Hello from Anomalous Dimension!\n";
    anomalous_result written = anomalous_call_console_write(rite, greeting, sizeof greeting);
    anomalous_rite_close(rite);
    return written.status == ANOMALOUS_OK && written.value == sizeof greeting - 1 ? 0 : 1;
}
