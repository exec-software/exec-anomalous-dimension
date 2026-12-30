/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * The vessel uses the ASCII C locale. Pass EOF or an unsigned char
 * promoted to int. A plain char may need a cast before promotion.
 */
#ifndef ANOMALOUS_FREESTANDING_CTYPE_H
#define ANOMALOUS_FREESTANDING_CTYPE_H

#ifdef __cplusplus
extern "C" {
#define ANOMALOUS_CTYPE_NOEXCEPT noexcept
#else
#define ANOMALOUS_CTYPE_NOEXCEPT
#endif

int isalnum(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isalpha(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isblank(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int iscntrl(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isdigit(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isgraph(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int islower(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isprint(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int ispunct(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isspace(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isupper(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int isxdigit(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int tolower(int c) ANOMALOUS_CTYPE_NOEXCEPT;
int toupper(int c) ANOMALOUS_CTYPE_NOEXCEPT;

#undef ANOMALOUS_CTYPE_NOEXCEPT
#ifdef __cplusplus
}
#endif
#endif
