/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * C11 and C++20 source interface. A host supplies the entries it implements.
 * A bound entry can still be refused. Nothing here confers kernel rights.
 */
#ifndef ANOMALOUS_RITE_OPEN_H
#define ANOMALOUS_RITE_OPEN_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum {
    ANOMALOUS_OK,
    ANOMALOUS_INVALID,
    ANOMALOUS_CLOSED,
    ANOMALOUS_UNAVAILABLE,  /* known operation, missing callback */
    ANOMALOUS_SPECIFIED,   /* no callable binding in this kit */
    ANOMALOUS_UNKNOWN,
    ANOMALOUS_REFUSED,
    ANOMALOUS_HOST_ERROR
} anomalous_status;

typedef struct {
    anomalous_status status;
    int64_t value;          /* valid only on ANOMALOUS_OK */
} anomalous_result;

/* Capacities include space for the terminator. Byte counts exclude it. */
enum {
    ANOMALOUS_CONSOLE_MAX_BYTES = 4056,
    ANOMALOUS_INPUT_CAPACITY = 257,
    ANOMALOUS_FILL_MAX_PIXELS = 1338,
    ANOMALOUS_LINK_MAX_BYTES = 32,
    ANOMALOUS_LINK_CAPACITY = ANOMALOUS_LINK_MAX_BYTES + 1
};

/* Console, yield, fill and declaration return -1 on refusal. Send returns
 * 1 on success or 0 on refusal. Read and receive supply borrowed NUL-terminated
 * text valid until the next host call, or NULL on error. Only receive reserves
 * empty text for a policy refusal. The optional release runs after invalidation.
 * The host owns the current port and invalidates it after a refused declaration. */
typedef struct {
    int64_t (*console_write)(const char *message);
    const char *(*session_input_read)(void);
    int64_t (*task_yield)(void);
    int64_t (*display_fill)(int64_t x, int64_t y, int64_t width, int64_t height, int64_t colour);
    void (*release)(void);
    int64_t (*port_declare)(int64_t endpoint_slot, uint64_t tags);
    int64_t (*endpoint_send)(int64_t bond_slot, const char *message);
    const char *(*endpoint_receive)(int64_t endpoint_slot, int64_t purpose);
} anomalous_rite_host;

/* Zero-initialize a scope ONCE and keep it at a fixed address for the
 * lifetime of every handle, including closed handles. Copy handles, never
 * scopes. Serialize calls, opening and closing. Treat fields as private. */
typedef struct {
    anomalous_rite_host host;
    uint64_t generation;
    bool active;
} anomalous_rite_scope;

typedef struct {
    anomalous_rite_scope *scope;
    uint64_t generation;
} anomalous_rite;

static inline anomalous_status anomalous_rite_open(anomalous_rite_scope *scope,
        const anomalous_rite_host *host, anomalous_rite *out) {
    if (!scope || !host || !out || scope->active || scope->generation == UINT64_MAX)
        return ANOMALOUS_INVALID;
    scope->host = *host;
    scope->active = true;
    const anomalous_rite opened = {scope, ++scope->generation};
    *out = opened;
    return ANOMALOUS_OK;
}

static inline bool anomalous_rite_is_open(anomalous_rite rite) {
    return rite.scope && rite.scope->active && rite.scope->generation == rite.generation;
}

static inline anomalous_status anomalous_rite_close(anomalous_rite rite) {
    if (!anomalous_rite_is_open(rite))
        return ANOMALOUS_CLOSED;
    void (*release)(void) = rite.scope->host.release;
    rite.scope->active = false;
#ifdef __cplusplus
    rite.scope->host = {};
#else
    rite.scope->host = (anomalous_rite_host){0};
#endif
    if (release)
        release();
    return ANOMALOUS_OK;
}

typedef struct {
    const char *name;
    anomalous_status status;
} anomalous_rite_entry;

/* Enumerate until name is NULL. Positions are local to this catalogue. */
static inline anomalous_rite_entry anomalous_rite_at(anomalous_rite rite, size_t index) {
    if (!anomalous_rite_is_open(rite)) {
        const anomalous_rite_entry closed = {NULL, ANOMALOUS_CLOSED};
        return closed;
    }
    const anomalous_rite_host *host = &rite.scope->host;
    const anomalous_rite_entry entries[] = {
        {"console_write", host->console_write ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"session_input_read", host->session_input_read ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"task_yield", host->task_yield ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"display_fill", host->display_fill ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"port_declare", host->port_declare ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"endpoint_send", host->endpoint_send ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"endpoint_receive", host->endpoint_receive ? ANOMALOUS_OK : ANOMALOUS_UNAVAILABLE},
        {"task_exit", ANOMALOUS_SPECIFIED},
        {"input_read", ANOMALOUS_SPECIFIED},
        {"display_update", ANOMALOUS_SPECIFIED},
        {"semantic_surface_submit", ANOMALOUS_SPECIFIED},
        {"semantic_surface_read", ANOMALOUS_SPECIFIED}
    };
    if (index >= sizeof entries / sizeof entries[0]) {
        const anomalous_rite_entry unknown = {NULL, ANOMALOUS_UNKNOWN};
        return unknown;
    }
    return entries[index];
}

static inline anomalous_status anomalous_rite_reflect(anomalous_rite rite, const char *name) {
    if (!name)
        return ANOMALOUS_INVALID;
    for (size_t i = 0; ; ++i) {
        anomalous_rite_entry entry = anomalous_rite_at(rite, i);
        if (!entry.name)
            return entry.status;
        size_t j = 0;
        while (name[j] && name[j] == entry.name[j])
            ++j;
        if (name[j] == entry.name[j])
            return entry.status;
    }
}

static inline anomalous_result anomalous_rite_result(anomalous_status status, int64_t value) {
    const anomalous_result result = {status, value};
    return result;
}

static inline anomalous_result anomalous_rite_checked(int64_t value, int64_t minimum, int64_t maximum) {
    if (value == -1)
        return anomalous_rite_result(ANOMALOUS_REFUSED, 0);
    if (value < minimum || value > maximum)
        return anomalous_rite_result(ANOMALOUS_HOST_ERROR, 0);
    return anomalous_rite_result(ANOMALOUS_OK, value);
}

/* Ny text is NUL-free UTF-8. Reject overlong forms, surrogate code points
 * and code points outside Unicode before the native host sees the message. */
static inline bool anomalous_rite_valid_text(const char *data, size_t length) {
    const unsigned char *bytes = (const unsigned char *)data;
    for (size_t i = 0; i < length; ) {
        unsigned char lead = bytes[i++];
        if (!lead)
            return false;
        if (lead < 0x80)
            continue;
        if (lead < 0xc2 || lead > 0xf4)
            return false;
        size_t extra = lead < 0xe0 ? 1 : lead < 0xf0 ? 2 : 3;
        if (extra > length - i)
            return false;
        if ((lead == 0xe0 && bytes[i] < 0xa0) || (lead == 0xed && bytes[i] >= 0xa0) ||
            (lead == 0xf0 && bytes[i] < 0x90) || (lead == 0xf4 && bytes[i] >= 0x90))
            return false;
        for (size_t j = 0; j < extra; ++j) {
            if ((bytes[i++] & 0xc0) != 0x80)
                return false;
        }
    }
    return true;
}

/* Supply the exact extent including the final NUL. Reject empty, oversized
 * or embedded-NUL messages before invoking the native text entry. */
static inline anomalous_result anomalous_call_console_write(anomalous_rite rite,
        const char *message, size_t extent) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.console_write)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    if (!message || extent < 2 || extent > ANOMALOUS_CONSOLE_MAX_BYTES + 1 || message[extent - 1])
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    if (!anomalous_rite_valid_text(message, extent - 1))
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    return anomalous_rite_checked(rite.scope->host.console_write(message), 0, (int64_t)extent - 1);
}

/* Reserve the full capacity before consuming the event. The caller owns the
 * copy on success. The byte count excludes the terminator. */
static inline anomalous_result anomalous_call_session_input_read(anomalous_rite rite,
        char *out, size_t capacity) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.session_input_read)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    if (!out || capacity < ANOMALOUS_INPUT_CAPACITY)
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    const char *line = rite.scope->host.session_input_read();
    if (!line || !line[0])
        return anomalous_rite_result(ANOMALOUS_HOST_ERROR, 0);
    size_t n = 0;
    while (n < ANOMALOUS_INPUT_CAPACITY && line[n])
        ++n;
    if (n == ANOMALOUS_INPUT_CAPACITY || !anomalous_rite_valid_text(line, n))
        return anomalous_rite_result(ANOMALOUS_HOST_ERROR, 0);
    for (size_t i = 0; i <= n; ++i)
        out[i] = line[i];
    return anomalous_rite_result(ANOMALOUS_OK, (int64_t)n);
}

static inline anomalous_result anomalous_call_task_yield(anomalous_rite rite) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.task_yield)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    return anomalous_rite_checked(rite.scope->host.task_yield(), 1, INT64_MAX);
}

static inline anomalous_result anomalous_call_display_fill(anomalous_rite rite,
        int64_t x, int64_t y, int64_t width, int64_t height, int64_t colour) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.display_fill)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    if (x < 0 || x > UINT32_MAX || y < 0 || y > UINT32_MAX || colour < 0 || colour > 0xffffff ||
            width <= 0 || height <= 0 || width > ANOMALOUS_FILL_MAX_PIXELS / height)
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    int64_t count = rite.scope->host.display_fill(x, y, width, height, colour);
    int64_t expected = width * height * 3;
    return anomalous_rite_checked(count, expected, expected);
}

/* The result is a slot, not a Boolean. Slot zero is a valid declaration.
 * The tags are the full bit mask requested within the host's exposure. */
static inline anomalous_result anomalous_call_port_declare(anomalous_rite rite,
        int64_t endpoint_slot, uint64_t tags) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.port_declare)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    if (endpoint_slot < 0)
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    return anomalous_rite_checked(rite.scope->host.port_declare(endpoint_slot, tags), 0, INT64_MAX);
}

/* The fixture accepts only nonempty printable ASCII on the link route. */
static inline bool anomalous_rite_link_text(const char *message, size_t length) {
    if (!message || !length || length > ANOMALOUS_LINK_MAX_BYTES)
        return false;
    for (size_t i = 0; i < length; ++i) {
        unsigned char byte = (unsigned char)message[i];
        if (byte < 0x20 || byte > 0x7e)
            return false;
    }
    return true;
}

/* Send through the current port. Supply the exact extent including the NUL. */
static inline anomalous_result anomalous_call_endpoint_send(anomalous_rite rite,
        int64_t bond_slot, const char *message, size_t extent) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.endpoint_send)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    if (bond_slot < 0 || !extent || !anomalous_rite_link_text(message, extent - 1) || message[extent - 1])
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    int64_t sent = rite.scope->host.endpoint_send(bond_slot, message);
    if (!sent)
        return anomalous_rite_result(ANOMALOUS_REFUSED, 0);
    if (sent != 1)
        return anomalous_rite_result(ANOMALOUS_HOST_ERROR, 0);
    return anomalous_rite_result(ANOMALOUS_OK, 1);
}

/* Check capacity and purpose before attempting to consume a value. A denied
 * request leaves the value queued. Only success modifies the caller's buffer. */
static inline anomalous_result anomalous_call_endpoint_receive(anomalous_rite rite,
        int64_t endpoint_slot, int64_t purpose, char *out, size_t capacity) {
    if (!anomalous_rite_is_open(rite))
        return anomalous_rite_result(ANOMALOUS_CLOSED, 0);
    if (!rite.scope->host.endpoint_receive)
        return anomalous_rite_result(ANOMALOUS_UNAVAILABLE, 0);
    if (endpoint_slot < 0 || purpose < 0 || purpose > UINT32_MAX || !out || capacity < ANOMALOUS_LINK_CAPACITY)
        return anomalous_rite_result(ANOMALOUS_INVALID, 0);
    const char *message = rite.scope->host.endpoint_receive(endpoint_slot, purpose);
    if (!message)
        return anomalous_rite_result(ANOMALOUS_HOST_ERROR, 0);
    if (!message[0])
        return anomalous_rite_result(ANOMALOUS_REFUSED, 0);
    size_t n = 0;
    while (n < ANOMALOUS_LINK_CAPACITY && message[n])
        ++n;
    if (!anomalous_rite_link_text(message, n))
        return anomalous_rite_result(ANOMALOUS_HOST_ERROR, 0);
    for (size_t i = 0; i <= n; ++i)
        out[i] = message[i];
    return anomalous_rite_result(ANOMALOUS_OK, (int64_t)n);
}

#ifdef __cplusplus
}
#endif

#endif
