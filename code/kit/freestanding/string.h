/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 * Byte and string operations for a freestanding vessel. Release the
 * owned strings returned by strdup and strndup with free.
 */
#ifndef ANOMALOUS_FREESTANDING_STRING_H
#define ANOMALOUS_FREESTANDING_STRING_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif
void *memcpy(void *destination, const void *source, size_t count);
void *memccpy(void *destination, const void *source, int value, size_t count);
void *memmove(void *destination, const void *source, size_t count);
void *memset(void *destination, int value, size_t count);
void *memset_explicit(void *destination, int value, size_t count);
int memcmp(const void *left, const void *right, size_t count);
char *strcpy(char *destination, const char *source);
char *strncpy(char *destination, const char *source, size_t count);
char *strcat(char *destination, const char *source);
char *strncat(char *destination, const char *source, size_t count);
int strcmp(const char *left, const char *right);
int strncmp(const char *left, const char *right, size_t count);
size_t strspn(const char *text, const char *accept);
size_t strcspn(const char *text, const char *reject);
size_t strlen(const char *text);
#if defined(__cplusplus) || __STDC_VERSION__ >= 202311L
char *strdup(const char *source);
char *strndup(const char *source, size_t count);
#endif
#ifdef __cplusplus
}

/* Both C++ overloads call the same native C function. */
extern "C++" {
void *memchr(void *data, int value, size_t count) __asm__("memchr");
const void *memchr(const void *data, int value, size_t count) __asm__("memchr");
char *strchr(char *text, int value) __asm__("strchr");
const char *strchr(const char *text, int value) __asm__("strchr");
char *strrchr(char *text, int value) __asm__("strrchr");
const char *strrchr(const char *text, int value) __asm__("strrchr");
char *strpbrk(char *text, const char *accept) __asm__("strpbrk");
const char *strpbrk(const char *text, const char *accept) __asm__("strpbrk");
char *strstr(char *text, const char *substring) __asm__("strstr");
const char *strstr(const char *text, const char *substring) __asm__("strstr");
}
#else
void *memchr(const void *data, int value, size_t count);
char *strchr(const char *text, int value);
char *strrchr(const char *text, int value);
char *strpbrk(const char *text, const char *accept);
char *strstr(const char *text, const char *substring);

#if __STDC_VERSION__ >= 202311L && !defined(ANOMALOUS_STRING_IMPLEMENTATION)
/* C23 keeps the ordinary function when its macro is suppressed. The
 * unevaluated conditional converts any object pointer to a qualified
 * void pointer. Its second pointer operand must not be a null pointer
 * constant. Only the selected call evaluates the arguments. */
#define ANOMALOUS_SEARCH_RESULT(source, type, call) \
    _Generic(1 ? (source) : (void *)(char *)0, const void *: (const type *)(call), default: (call))
#define memchr(s, c, n) ANOMALOUS_SEARCH_RESULT(s, void, (memchr)((s), (c), (n)))
#define strchr(s, c) ANOMALOUS_SEARCH_RESULT(s, char, (strchr)((s), (c)))
#define strrchr(s, c) ANOMALOUS_SEARCH_RESULT(s, char, (strrchr)((s), (c)))
#define strpbrk(s, t) ANOMALOUS_SEARCH_RESULT(s, char, (strpbrk)((s), (t)))
#define strstr(s, t) ANOMALOUS_SEARCH_RESULT(s, char, (strstr)((s), (t)))
#endif
#endif
#endif
