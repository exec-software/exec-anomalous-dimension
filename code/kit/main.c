/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Ny owns the context. The selected C entry has an explicit prototype
 * because an ELF symbol alone cannot distinguish the two signatures.
 */
#include <anomalous.rite/vessel.h>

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
    return main(argc, argv);
#else
    char name[] = ANOMALOUS_PROGRAM_NAME;
    char *argv[] = {name, NULL};
    return main(1, argv);
#endif
}
#endif
