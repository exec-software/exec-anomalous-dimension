/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Local stand-ins use the vessel's exact symbol names and signatures.
 * No kernel is invoked here.
 */
#include <anomalous.rite/vessel.h>
#include <anomalous.warrant/open.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>

static unsigned writes, reads, fills, releases;
static int64_t yields;
static int64_t write_reply;
static const char *input;
static anomalous_rite saved;
static unsigned declarations, sends, receives;
static int64_t port_reply, send_reply, received_purpose;
static uint64_t declared_tags;
static const char *delivery;
static char offered[ANOMALOUS_LINK_CAPACITY];

int64_t anomalous_rite_console_write(const char *message) {
    assert(message && *message);
    ++writes;
    return write_reply;
}

const char *anomalous_rite_input_read(void) {
    ++reads;
    return input;
}

int64_t anomalous_rite_yield(void) {
    return ++yields;
}

int64_t anomalous_rite_display_fill(int64_t x, int64_t y, int64_t width,
                                    int64_t height, int64_t colour) {
    assert(x == 4 && y == 7 && colour == 0x336699);
    ++fills;
    return 3 * width * height;
}

int64_t anomalous_rite_port_declare(int64_t endpoint_slot, uint64_t tags) {
    assert(endpoint_slot == 1);
    ++declarations;
    declared_tags = tags;
    return port_reply;
}

int64_t anomalous_rite_endpoint_send(int64_t bond_slot, const char *message) {
    assert(bond_slot == 0 && message && strlen(message) < sizeof offered);
    ++sends;
    memcpy(offered, message, strlen(message) + 1);
    return send_reply;
}

const char *anomalous_rite_endpoint_receive(int64_t endpoint_slot, int64_t purpose) {
    assert(endpoint_slot == 0);
    ++receives;
    received_purpose = purpose;
    return purpose == 99 ? "" : delivery;
}

static void release(void) {
    ++releases;
    assert(anomalous_rite_close(saved) == ANOMALOUS_CLOSED);
    assert(anomalous_call_task_yield(saved).status == ANOMALOUS_CLOSED);
}

static void check_text(anomalous_rite rite) {
    char message[ANOMALOUS_CONSOLE_MAX_BYTES + 1];
    memset(message, 'x', sizeof message);
    assert(anomalous_call_console_write(rite, NULL, 2).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, "", 1).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, "a\0b", 4).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, message, sizeof message).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, message, SIZE_MAX).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, "\xe2\x82", 3).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, "\xc0\x80", 3).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, "\xed\xa0\x80", 4).status == ANOMALOUS_INVALID);
    assert(anomalous_call_console_write(rite, "\xf4\x90\x80\x80", 5).status == ANOMALOUS_INVALID);
    assert(writes == 0);
    message[sizeof message - 1] = 0;
    write_reply = ANOMALOUS_CONSOLE_MAX_BYTES;
    anomalous_result result = anomalous_call_console_write(rite, message, sizeof message);
    assert(result.status == ANOMALOUS_OK && result.value == write_reply && writes == 1);
    const char unicode[] = "\xc2\xa3\xe2\x82\xac\xf0\x9f\x8e\x89";
    write_reply = sizeof unicode - 1;
    assert(anomalous_call_console_write(rite, unicode, sizeof unicode).status == ANOMALOUS_OK);
    write_reply = 1;
    result = anomalous_call_console_write(rite, "xy", 3);
    assert(result.status == ANOMALOUS_OK && result.value == 1);
    write_reply = -1;
    assert(anomalous_call_console_write(rite, "x", 2).status == ANOMALOUS_REFUSED);
    write_reply = 2;
    assert(anomalous_call_console_write(rite, "x", 2).status == ANOMALOUS_HOST_ERROR);
    write_reply = -2;
    assert(anomalous_call_console_write(rite, "x", 2).status == ANOMALOUS_HOST_ERROR);

    char out[ANOMALOUS_INPUT_CAPACITY] = "untouched";
    assert(anomalous_call_session_input_read(rite, NULL, sizeof out).status == ANOMALOUS_INVALID);
    assert(anomalous_call_session_input_read(rite, out, sizeof out - 1).status == ANOMALOUS_INVALID);
    assert(reads == 0);
    assert(anomalous_call_session_input_read(rite, out, sizeof out).status == ANOMALOUS_HOST_ERROR);
    input = message;
    assert(anomalous_call_session_input_read(rite, out, sizeof out).status == ANOMALOUS_HOST_ERROR);
    assert(strcmp(out, "untouched") == 0);
    message[sizeof out - 1] = 0;
    result = anomalous_call_session_input_read(rite, out, sizeof out);
    assert(result.status == ANOMALOUS_OK && result.value == sizeof out - 1);
    message[0] = 'y';
    assert(out[0] == 'x' && out[sizeof out - 1] == 0 && reads == 3);
}

static void check_fill(anomalous_rite rite) {
    assert(anomalous_call_display_fill(rite, -1, 0, 1, 1, 0).status == ANOMALOUS_INVALID);
    assert(anomalous_call_display_fill(rite, 0, INT64_MAX, 1, 1, 0).status == ANOMALOUS_INVALID);
    assert(anomalous_call_display_fill(rite, 0, 0, 1, 1, 0x1000000).status == ANOMALOUS_INVALID);
    assert(anomalous_call_display_fill(rite, 0, 0, 0, 1, 0).status == ANOMALOUS_INVALID);
    assert(anomalous_call_display_fill(rite, 0, 0, 1, 0, 0).status == ANOMALOUS_INVALID);
    assert(anomalous_call_display_fill(rite, 0, 0, INT64_MAX, INT64_MAX, 0).status == ANOMALOUS_INVALID);
    assert(anomalous_call_display_fill(rite, 0, 0, 3, 447, 0).status == ANOMALOUS_INVALID);
    assert(fills == 0);
    anomalous_result result = anomalous_call_display_fill(rite, 4, 7, 3, 446, 0x336699);
    assert(result.status == ANOMALOUS_OK && result.value == 4014 && fills == 1);
}

static void check_links(anomalous_rite rite) {
    assert(anomalous_call_port_declare(rite, -1, 1).status == ANOMALOUS_INVALID);
    assert(declarations == 0);
    port_reply = -2;
    assert(anomalous_call_port_declare(rite, 1, UINT64_MAX).status == ANOMALOUS_HOST_ERROR);
    assert(declared_tags == UINT64_MAX);
    port_reply = -1;
    assert(anomalous_call_port_declare(rite, 1, 0).status == ANOMALOUS_REFUSED);
    port_reply = 0;
    anomalous_result result = anomalous_call_port_declare(rite, 1, 1);
    assert(result.status == ANOMALOUS_OK && result.value == 0);
    assert(declarations == 3 && declared_tags == 1);

    char full[ANOMALOUS_LINK_CAPACITY + 1];
    memset(full, '~', sizeof full);
    full[sizeof full - 1] = 0;
    assert(anomalous_call_endpoint_send(rite, -1, "x", 2).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, NULL, 2).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, "", 0).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, "", 1).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, "a\0b", 4).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, "x\n", 3).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, "\x7f", 2).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, "\xc2\xa3", 3).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, full, sizeof full).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, full, sizeof full - 1).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_send(rite, 0, full, SIZE_MAX).status == ANOMALOUS_INVALID);
    assert(sends == 0);
    send_reply = -1;
    assert(anomalous_call_endpoint_send(rite, 0, "x", 2).status == ANOMALOUS_HOST_ERROR);
    send_reply = 2;
    assert(anomalous_call_endpoint_send(rite, 0, "x", 2).status == ANOMALOUS_HOST_ERROR);
    send_reply = 0;
    assert(anomalous_call_endpoint_send(rite, 0, "hello", 6).status == ANOMALOUS_REFUSED);
    send_reply = 1;
    result = anomalous_call_endpoint_send(rite, 0, "hello", 6);
    assert(result.status == ANOMALOUS_OK && result.value == 1 && sends == 4);
    assert(strcmp(offered, "hello") == 0);

    char out[ANOMALOUS_LINK_CAPACITY] = "untouched";
    assert(anomalous_call_endpoint_receive(rite, 0, 7, NULL, sizeof out).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_receive(rite, 0, 7, out, sizeof out - 1).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_receive(rite, -1, 7, out, sizeof out).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_receive(rite, 0, -1, out, sizeof out).status == ANOMALOUS_INVALID);
    assert(anomalous_call_endpoint_receive(rite, 0, INT64_MAX, out, sizeof out).status == ANOMALOUS_INVALID);
    assert(receives == 0);
    delivery = NULL;
    assert(anomalous_call_endpoint_receive(rite, 0, 7, out, sizeof out).status == ANOMALOUS_HOST_ERROR);
    delivery = full;
    assert(anomalous_call_endpoint_receive(rite, 0, 7, out, sizeof out).status == ANOMALOUS_HOST_ERROR);
    delivery = "bad\n";
    assert(anomalous_call_endpoint_receive(rite, 0, 7, out, sizeof out).status == ANOMALOUS_HOST_ERROR);
    delivery = offered;
    assert(anomalous_call_endpoint_receive(rite, 0, 99, out, sizeof out).status == ANOMALOUS_REFUSED);
    assert(receives == 4 && received_purpose == 99 && strcmp(out, "untouched") == 0);
    result = anomalous_call_endpoint_receive(rite, 0, 7, out, sizeof out);
    assert(result.status == ANOMALOUS_OK && result.value == 5 && received_purpose == 7);
    offered[0] = 'X';
    assert(strcmp(out, "hello") == 0);

    full[0] = ' ';
    full[sizeof out - 1] = 0;
    assert(anomalous_call_endpoint_send(rite, 0, full, sizeof out).status == ANOMALOUS_OK);
    result = anomalous_call_endpoint_receive(rite, 0, UINT32_MAX, out, sizeof out);
    assert(result.status == ANOMALOUS_OK && result.value == ANOMALOUS_LINK_MAX_BYTES);
    assert(received_purpose == UINT32_MAX && strcmp(out, full) == 0);
}

static void check_lifetime(void) {
    anomalous_rite_scope scope = {0};
    anomalous_rite_host host = anomalous_rite_vessel_host();
    host.release = release;
    anomalous_rite rite = {0};
    assert(anomalous_rite_open(NULL, &host, &rite) == ANOMALOUS_INVALID);
    assert(anomalous_rite_open(&scope, &host, &rite) == ANOMALOUS_OK);
    saved = rite;
    assert(anomalous_rite_open(&scope, &host, &rite) == ANOMALOUS_INVALID);
    host = (anomalous_rite_host){0};  /* open took a snapshot */
    assert(anomalous_rite_reflect(rite, NULL) == ANOMALOUS_INVALID);
    assert(anomalous_rite_reflect(rite, "console") == ANOMALOUS_UNKNOWN);
    assert(anomalous_rite_reflect(rite, "console_write_extra") == ANOMALOUS_UNKNOWN);
    assert(anomalous_rite_reflect(rite, "input_read") == ANOMALOUS_SPECIFIED);
    assert(anomalous_rite_reflect(rite, "endpoint_send") == ANOMALOUS_OK);
    for (size_t i = 0; ; ++i) {
        anomalous_rite_entry entry = anomalous_rite_at(rite, i);
        if (!entry.name)
            break;
        assert(entry.status == anomalous_rite_reflect(rite, entry.name));
        assert(entry.status == ANOMALOUS_OK || entry.status == ANOMALOUS_SPECIFIED);
        printf("%s %s\n", entry.status == ANOMALOUS_OK ? "proven" : "specified", entry.name);
    }
    check_text(rite);
    check_fill(rite);
    check_links(rite);
    assert(anomalous_call_task_yield(rite).value == 1);
    assert(anomalous_rite_close(rite) == ANOMALOUS_OK);
    assert(anomalous_rite_close(saved) == ANOMALOUS_CLOSED && releases == 1);
    assert(anomalous_rite_reflect(saved, "console_write") == ANOMALOUS_CLOSED);
    assert(anomalous_call_console_write(saved, "x", 2).status == ANOMALOUS_CLOSED);
    assert(anomalous_call_session_input_read(saved, NULL, 0).status == ANOMALOUS_CLOSED);
    assert(anomalous_call_display_fill(saved, 0, 0, 1, 1, 0).status == ANOMALOUS_CLOSED);

    host.task_yield = anomalous_rite_yield;
    assert(anomalous_rite_open(&scope, &host, &rite) == ANOMALOUS_OK);
    assert(anomalous_rite_reflect(rite, "console_write") == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_console_write(rite, "x", 2).status == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_session_input_read(rite, NULL, 0).status == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_display_fill(rite, 0, 0, 1, 1, 0).status == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_task_yield(saved).status == ANOMALOUS_CLOSED);
    assert(anomalous_call_port_declare(saved, 1, 1).status == ANOMALOUS_CLOSED);
    assert(anomalous_call_endpoint_send(saved, 0, "x", 2).status == ANOMALOUS_CLOSED);
    assert(anomalous_call_endpoint_receive(saved, 0, 7, NULL, 0).status == ANOMALOUS_CLOSED);
    assert(anomalous_rite_reflect(rite, "port_declare") == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_rite_reflect(rite, "endpoint_send") == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_rite_reflect(rite, "endpoint_receive") == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_port_declare(rite, 1, 1).status == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_endpoint_send(rite, 0, "x", 2).status == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_call_endpoint_receive(rite, 0, 7, NULL, 0).status == ANOMALOUS_UNAVAILABLE);
    assert(anomalous_rite_close(saved) == ANOMALOUS_CLOSED);
    assert(anomalous_call_task_yield(rite).value == 2);
    assert(anomalous_rite_close(rite) == ANOMALOUS_OK && releases == 1);
    scope.generation = UINT64_MAX;
    assert(anomalous_rite_open(&scope, &host, &rite) == ANOMALOUS_INVALID);
}

static void check_warrants(void) {
    const char *links[] = {"expose", "emit", "connect", "use", "act"};
    const char *effects[] = {"arrangement", "preference", "execute", "outward", "destructive", "interrupt"};
    for (int i = 0; i < ANOMALOUS_LINK_COUNT; ++i)
        assert(strcmp(anomalous_warrant_link_name(i), links[i]) == 0);
    for (int i = 0; i < ANOMALOUS_CONSEQUENCE_COUNT; ++i) {
        assert(strcmp(anomalous_warrant_consequence_name(i), effects[i]) == 0);
        assert(anomalous_warrant_unattended_may(i) == (i < 2));
    }
    assert(strcmp(anomalous_warrant_link_name(-1), "unknown") == 0);
    assert(strcmp(anomalous_warrant_consequence_name(INT64_MAX), "unknown") == 0);
    assert(!anomalous_warrant_unattended_may(-1));
    assert(!anomalous_warrant_unattended_may(INT64_MAX));
    anomalous_warrant_verdict verdict = {false, "No grant", "Ask the owner", true};
    assert(!anomalous_warrant_is_allowed(verdict) && anomalous_warrant_is_grantable(verdict));
    verdict.allowed = true;
    assert(anomalous_warrant_is_allowed(verdict) && !anomalous_warrant_is_grantable(verdict));
    verdict.allowed = verdict.grantable = false;
    assert(!anomalous_warrant_is_allowed(verdict) && !anomalous_warrant_is_grantable(verdict));
}

int main(void) {
    check_lifetime();
    check_warrants();
    return 0;
}
