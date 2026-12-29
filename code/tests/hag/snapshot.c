/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * One captured render node. The label describes the source machine.
 * The guest never opens that label or a graphics device.
 */
#include <stdio.h>
#include "hag/utils/platform.h"

static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__);
static uint16_t record[3];

int hagPlatformEnumerateDrmDevices(HagDrmDeviceInfo *devices, int maximum) {
    if (!devices || maximum < 1)
        return 0;
    snprintf(devices->path, sizeof devices->path, "/dev/dri/renderD%u", (unsigned)record[0]);
    devices->vendorId = record[1];
    devices->deviceId = record[2];
    devices->subsystemVendorId = 0;
    devices->subsystemDeviceId = 0;
    return 1;
}

// Only the Linux comparison build renames the tool's entry point. Both
// builds validate the complete input before the tool prints its banner.
#if __STDC_HOSTED__
extern int hag_info_main(int, char **);
int main(void) {
#else
extern int main(int, char **);
#define hag_info_main main
int32_t anomalous_main(void) {
#endif
    FILE *input = fopen("input", "rb");
    if (!input)
        return 2;
    int valid = fread(record, 1, sizeof record, input) == sizeof record &&
                fgetc(input) == EOF && !ferror(input);
    if (fclose(input) || !valid || record[0] < 128 || record[0] > 191 ||
        !record[1] || record[1] == UINT16_MAX)
        return 2;

    char name[] = "hag-info";
    char *argv[] = {name, NULL};
    return hag_info_main(1, argv);
}
