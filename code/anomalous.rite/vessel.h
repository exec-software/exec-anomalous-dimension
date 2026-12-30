/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Optional binding to the seven symbols supplied by the Ny vessel's entry.S.
 * A vessel image must provide these symbols and its admission context. The
 * existing kernel demonstration expects a specific call sequence and data.
 * This adapter cannot catch a trap or make an unadmitted operation safe.
 */
#ifndef ANOMALOUS_RITE_VESSEL_H
#define ANOMALOUS_RITE_VESSEL_H

#include "open.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Implement once when linking a complete ELF with dimension vessel-link.
 * The Ny entry owns the runtime context and returns this status to the host. */
int32_t anomalous_main(void);

extern int64_t anomalous_rite_console_write(const char *message);
extern const char *anomalous_rite_input_read(void);
extern int64_t anomalous_rite_yield(void);
extern int64_t anomalous_rite_display_fill(int64_t x, int64_t y, int64_t width,
                                           int64_t height, int64_t colour);

extern int64_t anomalous_rite_port_declare(int64_t endpoint_slot, uint64_t tags);
extern int64_t anomalous_rite_endpoint_send(int64_t bond_slot, const char *message);
extern const char *anomalous_rite_endpoint_receive(int64_t endpoint_slot, int64_t purpose);

#ifdef __cplusplus
}
#endif

static inline anomalous_rite_host anomalous_rite_vessel_host(void) {
    const anomalous_rite_host host = {
        .console_write = anomalous_rite_console_write,
        .session_input_read = anomalous_rite_input_read,
        .task_yield = anomalous_rite_yield,
        .display_fill = anomalous_rite_display_fill,
        .release = NULL,
        .port_declare = anomalous_rite_port_declare,
        .endpoint_send = anomalous_rite_endpoint_send,
        .endpoint_receive = anomalous_rite_endpoint_receive
    };
    return host;
}

#endif
