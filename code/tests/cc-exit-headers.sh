#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
strict=(-Wall -Wextra -Werror -pedantic-errors -fsyntax-only)

# Falling through a non-void function would diagnose a missing noreturn.
for std in c99 c11 c23; do
    ./dimension cc "${strict[@]}" -std="$std" - <<'C'
#include <stdlib.h>
#if EXIT_SUCCESS != 0 || EXIT_FAILURE != 1
#error Unexpected termination codes
#endif
int finish(int status, void (*handler)(void)) {
    if (atexit(handler)) abort();
#if __STDC_VERSION__ >= 201112L
    if (at_quick_exit(handler)) quick_exit(EXIT_FAILURE);
#endif
    if (status) _Exit(status);
    exit(EXIT_SUCCESS);
}
C
done

check_headers() {
    for order in 'cstdlib stdlib.h' 'stdlib.h cstdlib'; do
        {
            for header in $order; do echo "#include <$header>"; done
            cat <<'CPP'
static_assert(EXIT_SUCCESS == 0 && EXIT_FAILURE == 1);
static_assert(&std::atexit == &::atexit && &std::at_quick_exit == &::at_quick_exit);
static_assert(&std::abort == &::abort && &std::exit == &::exit);
static_assert(&std::quick_exit == &::quick_exit && &std::_Exit == &::_Exit);
int finish(int status, void (*handler)()) {
    static_assert(noexcept(std::atexit(handler)) && noexcept(std::at_quick_exit(handler)));
    static_assert(noexcept(std::abort()) && noexcept(std::exit(0)));
    static_assert(noexcept(std::_Exit(0)) && noexcept(std::quick_exit(0)));
    if (std::atexit(handler)) std::abort();
    if (std::at_quick_exit(handler)) std::quick_exit(EXIT_FAILURE);
    if (status) std::_Exit(status);
    std::exit(EXIT_SUCCESS);
}
CPP
        } | "$@" "${strict[@]}" -
    done
}
check_headers env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG ./dimension c++
if [[ -n ${ANOMALOUS_GXX_INCLUDE:-}${ANOMALOUS_TEST_GXX:-} ]]; then
    check_headers ./dimension c++ --libstdc++
fi
echo 'C and C++ termination declarations passed.'
