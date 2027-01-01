// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#pragma once

#if !defined(__cplusplus) || !defined(__GXX_RTTI)
#error "Expected C++ RTTI"
#endif
#ifdef __cpp_exceptions
__asm__(".local __dimension_exceptions\n.set __dimension_exceptions, 1");
#endif
// Only selected archive members contribute to the runtime choice.
__asm__(".local __dimension_rtti\n.set __dimension_rtti, 1");
