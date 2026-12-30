# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Select the compiler with CC and CXX. Use the built-in object rules.
CFLAGS ?= -std=c23
CXXFLAGS ?= -std=c++23
CPPFLAGS += -MMD -MP

count: main.o libcounter.a
	$(CXX) $(LDFLAGS) -o $@ main.o -L. -lcounter

libcounter.a: counter.o
	$(AR) rcs $@ $^

-include main.d counter.d
