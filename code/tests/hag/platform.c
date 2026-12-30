/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "hag/utils/platform.h"

/* This profile grants console output and exit. It supplies no Linux DRM
 * namespace. A count of zero says nothing about physical GPU presence. */
int hagPlatformEnumerateDrmDevices(HagDrmDeviceInfo *devices, int maximum) {
    (void)devices;
    (void)maximum;
    return 0;
}
