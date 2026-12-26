/* Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Local vocabulary and predicates matching anomalous.warrant. These helpers
 * hold no host resources and cannot grant authority.
 */
#ifndef ANOMALOUS_WARRANT_OPEN_H
#define ANOMALOUS_WARRANT_OPEN_H

#include <stdbool.h>
#include <stdint.h>

enum {
    ANOMALOUS_LINK_EXPOSE,
    ANOMALOUS_LINK_EMIT,
    ANOMALOUS_LINK_CONNECT,
    ANOMALOUS_LINK_USE,
    ANOMALOUS_LINK_ACT,
    ANOMALOUS_LINK_COUNT
};

enum {
    ANOMALOUS_CONSEQUENCE_ARRANGEMENT,
    ANOMALOUS_CONSEQUENCE_PREFERENCE,
    ANOMALOUS_CONSEQUENCE_EXECUTE,
    ANOMALOUS_CONSEQUENCE_OUTWARD,
    ANOMALOUS_CONSEQUENCE_DESTRUCTIVE,
    ANOMALOUS_CONSEQUENCE_INTERRUPT,
    ANOMALOUS_CONSEQUENCE_COUNT
};

enum {
    ANOMALOUS_ACTOR_PERSON,
    ANOMALOUS_ACTOR_AGENT,
    ANOMALOUS_ACTOR_HOST
};

typedef struct {
    bool allowed;
    const char *because;   /* borrowed, nonempty reason */
    const char *remedy;    /* borrowed, empty when none */
    bool grantable;
} anomalous_warrant_verdict;

static inline const char *anomalous_warrant_link_name(int64_t link) {
    static const char *const names[] = {"expose", "emit", "connect", "use", "act"};
    return link >= 0 && link < ANOMALOUS_LINK_COUNT ? names[link] : "unknown";
}

static inline const char *anomalous_warrant_consequence_name(int64_t consequence) {
    static const char *const names[] = {
        "arrangement", "preference", "execute", "outward", "destructive", "interrupt"
    };
    return consequence >= 0 && consequence < ANOMALOUS_CONSEQUENCE_COUNT
        ? names[consequence] : "unknown";
}

static inline bool anomalous_warrant_unattended_may(int64_t consequence) {
    return consequence == ANOMALOUS_CONSEQUENCE_ARRANGEMENT ||
           consequence == ANOMALOUS_CONSEQUENCE_PREFERENCE;
}

static inline bool anomalous_warrant_is_allowed(anomalous_warrant_verdict verdict) {
    return verdict.allowed;
}

static inline bool anomalous_warrant_is_grantable(anomalous_warrant_verdict verdict) {
    return !verdict.allowed && verdict.grantable;
}

#endif
