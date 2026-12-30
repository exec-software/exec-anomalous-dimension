/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

/* Raw little-endian 16-bit samples. The sensor saturates at 15/16 scale.
 * Blend its factory curve with the observed cumulative distribution. */
enum { bins = 65536, white = 15 * bins / 16 };
static uint64_t histogram[bins];
static uint8_t curve[white] = {
#include "curve.inc"
};

static int collect(void) {
    /* The first read spans fifteen stack pages, the second reaches the
     * end of a full sixteen-page snapshot. Reject an incomplete sample. */
    uint8_t block[60 * 1024];
    size_t length;
    while ((length = fread(block, 1, sizeof block, stdin))) {
        if (length % 2)
            return 2;
        for (size_t i = 0; i < length; i += 2)
            ++histogram[block[i] | (block[i + 1] << 8)];
    }
    return ferror(stdin) || !feof(stdin);
}

int main(void) {
    uint32_t *cumulative = malloc(bins * sizeof *cumulative);
    if (!cumulative)
        return 3;
#ifdef __ANOMALOUS__
    /* A live 256 KiB allocation fills this profile's shared arena. */
    if (malloc(1) || realloc(cumulative, bins * sizeof *cumulative + 1))
        return 4;
#endif
    int status = collect();
    if (status) {
        free(cumulative);
        return status;
    }

    unsigned count = 0;
    for (unsigned i = 0; i < bins; ++i) {
        count += histogram[i];
        cumulative[i] = count;
    }
    unsigned median = 0;
    if (count) {
        while (cumulative[median] <= count / 2)
            ++median;
        for (unsigned i = 0; i < white; ++i)
            curve[i] = (curve[i] + 255 * cumulative[i] / count) / 2;
    }
    uint64_t sum = 0;
    for (unsigned i = 0; i < bins; ++i)
        sum += histogram[i] * (i < white ? curve[i] : 255);
    if (cumulative[bins - 1] != count)
        return 5;
    free(cumulative);
#ifdef __ANOMALOUS__
    /* UINT16_MAX used to mark free slots. It must survive a round trip
     * through a larger allocation and still be releasable at that size. */
    uint8_t *small = malloc(UINT16_MAX);
    if (!small)
        return 6;
    small[0] = 23;
    small[UINT16_MAX - 1] = 47;
    uint8_t *grown = realloc(small, 2 * bins);
    if (!grown || grown[0] != 23 || grown[UINT16_MAX - 1] != 47)
        return 7;
    small = realloc(grown, UINT16_MAX);
    if (!small || small[0] != 23 || small[UINT16_MAX - 1] != 47)
        return 8;
    free(small);

    /* Exercise the full-width size recorded by free and reuse every slot. */
    cumulative = calloc(bins, sizeof *cumulative);
    if (!cumulative)
        return 9;
    for (unsigned i = 0; i < bins; ++i)
        if (cumulative[i])
            return 10;
    free(cumulative);
#endif
    return printf("%u samples, median %u, mean %u, sum %llu\n", count, median,
                  count ? (unsigned)(sum / count) : 0, (unsigned long long)sum) < 0;
}
