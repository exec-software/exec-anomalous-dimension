/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 * C ABI for Clang's implicit block operations and NIL's byte/text hooks.
 * The x86-64 vessel has a flat address space and a 64-bit size_t.
 */
#include <stdint.h>
#define ANOMALOUS_STRING_IMPLEMENTATION
#include <string.h>

extern void *nyrt_mem_copy(void *destination, const void *source, uint64_t count);
extern uint64_t nyrt_str_length(const char *text);
extern int32_t nyrt_str_compare(const char *left, const char *right);

void *memcpy(void *destination, const void *source, size_t count) {
    return nyrt_mem_copy(destination, source, count);
}

void *memmove(void *destination, const void *source, size_t count) {
    unsigned char *out = destination;
    const unsigned char *in = source;
    if ((uintptr_t)out > (uintptr_t)in) {
        while (count) {
            --count;
            out[count] = in[count];
        }
    } else {
        for (size_t index = 0; index < count; ++index)
            out[index] = in[index];
    }
    return destination;
}

void *memset(void *destination, int value, size_t count) {
    unsigned char *out = destination;
    for (size_t index = 0; index < count; ++index)
        out[index] = (unsigned char)value;
    return destination;
}

int memcmp(const void *left, const void *right, size_t count) {
    const unsigned char *a = left;
    const unsigned char *b = right;
    for (size_t index = 0; index < count; ++index) {
        if (a[index] != b[index])
            return (int)a[index] - (int)b[index];
    }
    return 0;
}

size_t strlen(const char *text) {
    return nyrt_str_length(text);
}

int strcmp(const char *left, const char *right) {
    return nyrt_str_compare(left, right);
}

void *memccpy(void *destination, const void *source, int value, size_t count) {
    unsigned char *out = destination;
    const unsigned char *in = source;
    for (size_t index = 0; index < count; ++index) {
        out[index] = in[index];
        if (out[index] == (unsigned char)value)
            return out + index + 1;
    }
    return NULL;
}

void *memset_explicit(void *destination, int value, size_t count) {
    /* Keep the stores observable even if no one reads the bytes again. */
    volatile unsigned char *out = destination;
    for (size_t index = 0; index < count; ++index)
        out[index] = (unsigned char)value;
    return destination;
}

void *memchr(const void *data, int value, size_t count) {
    const unsigned char *bytes = data;
    for (size_t index = 0; index < count; ++index) {
        if (bytes[index] == (unsigned char)value)
            return (void *)(bytes + index);
    }
    return NULL;
}

char *strcpy(char *destination, const char *source) {
    char *out = destination;
    while ((*out++ = *source++) != '\0') {
    }
    return destination;
}

char *strncpy(char *destination, const char *source, size_t count) {
    size_t index = 0;
    while (index < count && source[index] != '\0') {
        destination[index] = source[index];
        ++index;
    }
    /* Pad a short source. A full-width copy has no extra terminator. */
    while (index < count)
        destination[index++] = '\0';
    return destination;
}

char *strcat(char *destination, const char *source) {
    strcpy(destination + strlen(destination), source);
    return destination;
}

char *strncat(char *destination, const char *source, size_t count) {
    char *end = destination + strlen(destination);
    size_t index = 0;
    while (index < count && source[index] != '\0') {
        end[index] = source[index];
        ++index;
    }
    end[index] = '\0';
    return destination;
}

int strncmp(const char *left, const char *right, size_t count) {
    for (size_t index = 0; index < count; ++index) {
        unsigned char a = (unsigned char)left[index];
        unsigned char b = (unsigned char)right[index];
        if (a != b || a == 0)
            return (int)a - (int)b;
    }
    return 0;
}

char *strchr(const char *text, int value) {
    do {
        if (*text == (char)value)
            return (char *)text;
    } while (*text++);
    return NULL;
}

char *strrchr(const char *text, int value) {
    const char *last = NULL;
    do {
        if (*text == (char)value)
            last = text;
    } while (*text++);
    return (char *)last;
}

size_t strspn(const char *text, const char *accept) {
    size_t length = 0;
    while (text[length] && strchr(accept, text[length]))
        ++length;
    return length;
}

size_t strcspn(const char *text, const char *reject) {
    size_t length = 0;
    while (text[length] && !strchr(reject, text[length]))
        ++length;
    return length;
}

char *strpbrk(const char *text, const char *accept) {
    const char *match = text + strcspn(text, accept);
    return *match ? (char *)match : NULL;
}

char *strstr(const char *text, const char *substring) {
    if (!*substring)
        return (char *)text;
    size_t length = strlen(substring);
    while (*text) {
        if (*text == *substring && strncmp(text, substring, length) == 0)
            return (char *)text;
        ++text;
    }
    return NULL;
}
