/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Execute runtime shim for C. A client of the runtime, not a second source of
 * truth: it reads .execute/ and appends to the Enigama log, and never creates
 * a directory or initialises the store. See ../readme.md for the contract.
 *
 * Every call reports failure through a return code and leaves its output
 * buffer untouched; none of them exits or prints on its own behalf.
 */
#ifndef EXECUTE_RUNTIME_H
#define EXECUTE_RUNTIME_H

#include <stddef.h>

#define EXECUTE_OK 0
#define EXECUTE_NOT_FOUND 1  /* no runtime at or above the start directory */
#define EXECUTE_IO 2         /* the config or log could not be read/written */
#define EXECUTE_SUBSET 3     /* the config left the supported nildata subset */
#define EXECUTE_RANGE 4      /* a path or value did not fit the caller's buffer */

/* The fields of .execute/project.nildata that the subset defines. */
typedef struct {
    char name[256];
    char project_type[64];
    char sdk[512];
    char enigama[512];
} execute_project;

/* Walk up from start_directory for the directory holding
 * .execute/project.nildata. Writes an absolute path into root_out.
 * Answers EXECUTE_NOT_FOUND rather than falling back to the current
 * directory, because guessing a root writes into the wrong project. */
int execute_find_root(const char *start_directory, char *root_out, size_t root_size);

/* Read and parse the config. A line outside the subset answers
 * EXECUTE_SUBSET and fills detail_out with the offending line, so the caller
 * can report it rather than proceed on a partial parse. */
int execute_load(const char *root, execute_project *project_out,
                 char *detail_out, size_t detail_size);

/* Resolve a runtime area: runtime, toolchain, void, temp, pages, code. */
int execute_area(const char *root, const char *area_name,
                 char *path_out, size_t path_size);

/* True when path names a directory. A caller resolving an area with
 * execute_area needs this to report whether that area is present. */
int execute_is_directory(const char *path);

/* Append one line to the Enigama log. Answers EXECUTE_IO when Enigama is not
 * initialised; creating the store is 'execute enigama init'. */
int execute_log(const char *root, const char *message);

#endif /* EXECUTE_RUNTIME_H */
