/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Ny owns the context. The selected C entry has an explicit prototype
 * because an ELF symbol alone cannot distinguish the two signatures.
 */
#include <anomalous.rite/vessel.h>

#ifdef ANOMALOUS_MAIN_VOID
extern int main(void);

int32_t anomalous_main(void) {
    return main();
}
#else
extern int main(int argc, char **argv);

int32_t anomalous_main(void) {
    char name[] = ANOMALOUS_PROGRAM_NAME;
    char *argv[] = {name, NULL};
    return main(1, argv);
}
#endif
