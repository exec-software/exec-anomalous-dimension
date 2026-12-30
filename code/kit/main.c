/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Ny owns the context. The selected C entry has an explicit prototype
 * because an ELF symbol alone cannot distinguish the two signatures.
 */
#include <anomalous.rite/vessel.h>

#ifdef ANOMALOUS_INIT_ARRAY
#ifdef __cplusplus
extern "C" {
#endif
typedef void (*initializer)(void);
extern initializer const __dimension_init_begin[], __dimension_init_end[];
#ifdef __cplusplus
}
#endif

/* The Ny context, writable initializers and launch environment must all
 * be live before any application constructor runs. */
static void initialize(void) {
    for (initializer const *p = __dimension_init_begin; p != __dimension_init_end; ++p)
        (*p)();
}
#else
#define initialize() ((void)0)
#endif

#ifdef ANOMALOUS_STARTUP
#ifdef __cplusplus
extern "C"
#endif
int __dimension_startup(const char *name, char ***argv);
#endif

#ifdef ANOMALOUS_MAIN_VOID
extern int main(void);

int32_t anomalous_main(void) {
#ifdef ANOMALOUS_STARTUP
    char **argv;
    if (__dimension_startup(NULL, &argv) < 0)
        return 126;
#endif
    initialize();
    return main();
}
#else
extern int main(int argc, char **argv);

int32_t anomalous_main(void) {
#ifdef ANOMALOUS_STARTUP
    char **argv;
    int argc = __dimension_startup(ANOMALOUS_PROGRAM_NAME, &argv);
    if (argc < 0)
        return 126;
    initialize();
    return main(argc, argv);
#else
    char name[] = ANOMALOUS_PROGRAM_NAME;
    char *argv[] = {name, NULL};
    initialize();
    return main(1, argv);
#endif
}
#endif
