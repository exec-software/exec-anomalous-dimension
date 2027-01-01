/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "file_internal.h"
#include <anomalous.rite/vessel.h>
#include <string.h>

static unsigned char output_bytes[output_capacity];
struct named_output __dimension_output;

int __dimension_grant(const char *name, const unsigned char *data, size_t size) {
    if (size > output_capacity)
        return -1;
    if (size)
        memcpy(output_bytes, data, size);
    __dimension_output = (struct named_output){
        .name = name,
        .exists = !name || data != NULL,
        .storage = {output_bytes, size, output_capacity}
    };
    if (!name) {
        FILE *out = stdout;
        out->storage = &__dimension_output.storage;
        out->data = output_bytes;
        out->writable = true;
        out->write_only = true;
    }
    return 0;
}

/* A failed write changes neither the contents nor the cursor. Append
 * observes the current length, including truncation by a different open. */
int __dimension_store(FILE *stream, const void *data, size_t size) {
    if (stream->closed || !stream->writable)
        return file_error(stream, EBADF);
    if (!size)
        return 0;
    if (!data)
        return file_error(stream, EFAULT);
    struct storage *storage = stream->storage;
    size_t start = stream->append ? storage->length : (size_t)stream->position;
    if (start > storage->capacity || size > storage->capacity - start)
        return file_error(stream, ENOSPC);
    if (start > storage->length)
        memset(storage->bytes + storage->length, 0, start - storage->length);
    memcpy(storage->bytes + start, data, size);
    stream->position = (long)(start + size);
    if (start + size > storage->length)
        storage->length = start + size;
    return (int)size;
}

#if ANOMALOUS_WRITABLE == 2
extern unsigned char anomalous_ny_vessel_state_start[];
extern const unsigned char *__dimension_snapshot(size_t *length);

/* The first twelve bytes of DMS1 are no longer needed after teardown.
 * Publish a state-relative offset. The kernel rechecks the entire extent
 * after the task stops, before wiping the region. */
static int send_result(size_t length) {
    size_t size;
    unsigned char *header = (unsigned char *)__dimension_snapshot(&size);
    uintptr_t offset = (uintptr_t)output_bytes - (uintptr_t)anomalous_ny_vessel_state_start;
    if (!header || size < 12 || offset > UINT32_MAX || length > sizeof output_bytes)
        return 74;
    uint32_t fields[] = {(uint32_t)offset, (uint32_t)length};
    memcpy(header + 4, fields, sizeof fields);
    memcpy(header, "OUT1", 4);
    return 0;
}
#else
/* The existing console transports complete, NUL-free UTF-8 records. Each
 * 372-byte block needs 496 Base64 characters plus a five-byte prefix.
 * No guest-supplied path ever appears in an output control record. */
static int send_block(const unsigned char *p, size_t size) {
    static const char alphabet[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    char text[5 + 496 + 1] = "DMO1+";
    size_t used = 5;
    for (size_t i = 0; i < size; i += 3) {
        unsigned bits = (unsigned)p[i] << 16;
        if (size - i > 1)
            bits |= (unsigned)p[i + 1] << 8;
        if (size - i > 2)
            bits |= p[i + 2];
        text[used++] = alphabet[bits >> 18];
        text[used++] = alphabet[(bits >> 12) & 63];
        text[used++] = size - i > 1 ? alphabet[(bits >> 6) & 63] : '=';
        text[used++] = size - i > 2 ? alphabet[bits & 63] : '=';
    }
    text[used] = 0;
    return anomalous_rite_console_write(text) == (int64_t)used;
}

static int send_result(size_t length) {
    for (size_t offset = 0; offset < length; offset += 372) {
        size_t count = length - offset;
        if (!send_block(output_bytes + offset, count > 372 ? 372 : count))
            return 74;
    }
    char end[] = "DMO1=0000";
    for (int i = 8; i >= 5; --i) {
        end[i] = "0123456789abcdef"[length & 15];
        length >>= 4;
    }
    return anomalous_rite_console_write(end) == 9 ? 0 : 74;
}
#endif

int __dimension_writeback(int status) {
    if (status || !__dimension_output.storage.bytes)
        return status;
    if (!__dimension_output.exists)
        return 74;
    return send_result(__dimension_output.storage.length);
}
