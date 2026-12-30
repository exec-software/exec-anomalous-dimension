/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <ctype.h>

// ASCII letters differ by one bit. The range check still excludes
// punctuation, EOF and all high bytes after folding the case bit.
static bool letter(int c) {
    return ((unsigned)c | 0x20u) - 'a' < 26;
}

static bool decimal(int c) {
    return (unsigned)c - '0' < 10;
}

int isalnum(int c) {
    return letter(c) || decimal(c);
}

int isalpha(int c) {
    return letter(c);
}

int isblank(int c) {
    return c == ' ' || c == '\t';
}

int iscntrl(int c) {
    return (unsigned)c < 0x20 || c == 0x7f;
}

int isdigit(int c) {
    return decimal(c);
}

int isgraph(int c) {
    return c >= '!' && c <= '~';
}

int islower(int c) {
    return c >= 'a' && c <= 'z';
}

int isprint(int c) {
    return c >= ' ' && c <= '~';
}

int ispunct(int c) {
    return c >= '!' && c <= '~' && !letter(c) && !decimal(c);
}

int isspace(int c) {
    return c == ' ' || (c >= '\t' && c <= '\r');
}

int isupper(int c) {
    return c >= 'A' && c <= 'Z';
}

int isxdigit(int c) {
    return decimal(c) || ((unsigned)c | 0x20u) - 'a' < 6;
}

int tolower(int c) {
    return c >= 'A' && c <= 'Z' ? c + ('a' - 'A') : c;
}

int toupper(int c) {
    return c >= 'a' && c <= 'z' ? c - ('a' - 'A') : c;
}
