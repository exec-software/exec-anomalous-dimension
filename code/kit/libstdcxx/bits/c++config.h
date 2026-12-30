// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Linux enables wchar.h after including os_defines.h. Select the generic
// freestanding character traits once the vendor configuration is complete.
#pragma once
#include_next <bits/c++config.h>
#if _GLIBCXX_RELEASE == 13 || _GLIBCXX_RELEASE == 14
#undef _GLIBCXX_USE_WCHAR_T
#endif
