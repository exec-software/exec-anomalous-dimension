/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT */

/* realpath, stat and S_ISREG are POSIX, and -std=c99 alone hides them.
 * Without a feature macro the compiler takes realpath to return int and the
 * pointer comparison below is undefined.
 *
 * _XOPEN_SOURCE 700, not _POSIX_C_SOURCE 200809L: on this glibc the latter
 * does not expose realpath. Checked, not assumed. */
#define _XOPEN_SOURCE 700

#include "execute_runtime.h"

#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>

static const char *const EXECUTE_AREAS[] = {
    "runtime", "toolchain", "library", "files",
    "void", "temp", "pages", "code", NULL
};

/* Join two path parts, refusing rather than truncating. */
static int join_path(char *out, size_t size, const char *first, const char *second)
{
    int written = snprintf(out, size, "%s/%s", first, second);
    if (written < 0 || (size_t)written >= size) {
        return EXECUTE_RANGE;
    }
    return EXECUTE_OK;
}

static int is_regular_file(const char *path)
{
    struct stat details;
    return stat(path, &details) == 0 && S_ISREG(details.st_mode);
}

int execute_is_directory(const char *path)
{
    struct stat details;
    return stat(path, &details) == 0 && S_ISDIR(details.st_mode);
}

int execute_find_root(const char *start_directory, char *root_out, size_t root_size)
{
    char current[4096];
    if (realpath(start_directory, current) == NULL) {
        return EXECUTE_NOT_FOUND;
    }

    for (;;) {
        char candidate[4096];
        if (join_path(candidate, sizeof candidate, current,
                      ".execute/project.nildata") != EXECUTE_OK) {
            return EXECUTE_RANGE;
        }
        if (is_regular_file(candidate)) {
            size_t length = strlen(current);
            if (length + 1 > root_size) {
                return EXECUTE_RANGE;
            }
            memcpy(root_out, current, length + 1);
            return EXECUTE_OK;
        }

        char *separator = strrchr(current, '/');
        if (separator == NULL || separator == current) {
            return EXECUTE_NOT_FOUND;   /* reached the filesystem root */
        }
        *separator = '\0';
    }
}

/* Trim leading and trailing spaces and tabs in place. */
static char *trim(char *text)
{
    while (*text == ' ' || *text == '\t') {
        text++;
    }
    size_t length = strlen(text);
    while (length > 0 && (text[length - 1] == ' ' || text[length - 1] == '\t'
                          || text[length - 1] == '\r' || text[length - 1] == '\n')) {
        text[--length] = '\0';
    }
    return text;
}

static void assign_field(execute_project *project, const char *key, const char *value)
{
    if (strcmp(key, "name") == 0) {
        snprintf(project->name, sizeof project->name, "%s", value);
    } else if (strcmp(key, "projectType") == 0) {
        snprintf(project->project_type, sizeof project->project_type, "%s", value);
    } else if (strcmp(key, "sdk") == 0) {
        snprintf(project->sdk, sizeof project->sdk, "%s", value);
    } else if (strcmp(key, "enigama") == 0) {
        snprintf(project->enigama, sizeof project->enigama, "%s", value);
    }
    /* An unknown key inside the subset is kept, not an error: the runtime may
     * add fields, and an older shim should still read the ones it knows. */
}

int execute_load(const char *root, execute_project *project_out,
                 char *detail_out, size_t detail_size)
{
    char path[4096];
    if (join_path(path, sizeof path, root, ".execute/project.nildata") != EXECUTE_OK) {
        return EXECUTE_RANGE;
    }

    FILE *handle = fopen(path, "r");
    if (handle == NULL) {
        return EXECUTE_IO;
    }

    memset(project_out, 0, sizeof *project_out);

    char line[1024];
    int inside_object = 0;
    int result = EXECUTE_OK;
    while (fgets(line, sizeof line, handle) != NULL) {
        char *text = trim(line);
        if (*text == '\0' || *text == '#') {
            continue;
        }
        if (strncmp(text, "nildata ", 8) == 0) {
            continue;
        }
        if (strcmp(text, "object") == 0) {
            inside_object = 1;
            continue;
        }
        if (strcmp(text, "end object") == 0) {
            inside_object = 0;
            continue;
        }

        char *separator = strstr(text, " is ");
        char *value = (separator == NULL) ? NULL : separator + 4;
        if (!inside_object || separator == NULL) {
            snprintf(detail_out, detail_size, "%s", text);
            result = EXECUTE_SUBSET;
            break;
        }

        *separator = '\0';
        char *key = trim(text);
        value = trim(value);
        size_t value_length = strlen(value);
        if (value_length < 2 || value[0] != '"' || value[value_length - 1] != '"') {
            snprintf(detail_out, detail_size, "%s is %s", key, value);
            result = EXECUTE_SUBSET;
            break;
        }
        value[value_length - 1] = '\0';
        assign_field(project_out, key, value + 1);
    }

    fclose(handle);
    return result;
}

int execute_area(const char *root, const char *area_name,
                 char *path_out, size_t path_size)
{
    int known = 0;
    for (size_t index = 0; EXECUTE_AREAS[index] != NULL; index++) {
        if (strcmp(EXECUTE_AREAS[index], area_name) == 0) {
            known = 1;
            break;
        }
    }
    if (!known) {
        return EXECUTE_NOT_FOUND;
    }
    if (strcmp(area_name, "code") == 0) {   /* code/ sits beside the runtime */
        return join_path(path_out, path_size, root, "code");
    }
    char relative[256];
    if (snprintf(relative, sizeof relative, ".execute/%s", area_name) < 0) {
        return EXECUTE_RANGE;
    }
    return join_path(path_out, path_size, root, relative);
}

int execute_log(const char *root, const char *message)
{
    char path[4096];
    if (join_path(path, sizeof path, root,
                  ".execute/void/enigama/enigama.log") != EXECUTE_OK) {
        return EXECUTE_RANGE;
    }
    if (!is_regular_file(path)) {
        return EXECUTE_IO;   /* not initialised; that is enigama init's job */
    }
    FILE *handle = fopen(path, "a");
    if (handle == NULL) {
        return EXECUTE_IO;
    }
    fprintf(handle, "%s\n", message);
    fclose(handle);
    return EXECUTE_OK;
}

#ifdef EXECUTE_RUNTIME_MAIN
/* The shared conformance report. Every shim prints exactly this. */
int main(int argc, char **argv)
{
    const char *start = (argc > 1) ? argv[1] : ".";
    char root[4096];
    if (execute_find_root(start, root, sizeof root) != EXECUTE_OK) {
        fprintf(stderr, "execute: no .execute/project.nildata at or above %s\n", start);
        return 1;
    }

    execute_project project;
    char detail[1024] = {0};
    int loaded = execute_load(root, &project, detail, sizeof detail);
    if (loaded == EXECUTE_SUBSET) {
        fprintf(stderr, "execute: outside the supported subset: %s\n", detail);
        return 1;
    }
    if (loaded != EXECUTE_OK) {
        fprintf(stderr, "execute: cannot read the project config\n");
        return 1;
    }

    printf("execute runtime shim: c\n");
    printf("  name:        %s\n", project.name[0] ? project.name : "(unset)");
    printf("  projectType: %s\n", project.project_type[0] ? project.project_type : "(unset)");
    printf("  sdk:         %s\n", project.sdk[0] ? project.sdk : "(unset)");
    printf("  enigama:     %s\n", project.enigama[0] ? project.enigama : "(unset)");
    for (size_t index = 0; EXECUTE_AREAS[index] != NULL; index++) {
        char path[4096];
        if (execute_area(root, EXECUTE_AREAS[index], path, sizeof path) != EXECUTE_OK) {
            continue;
        }
        printf("  area %-9s %s\n", EXECUTE_AREAS[index],
               execute_is_directory(path) ? "present" : "absent");
    }
    return 0;
}
#endif
