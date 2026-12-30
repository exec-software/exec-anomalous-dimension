# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.22)
project(count LANGUAGES C CXX)
add_library(counter STATIC counter.c)
add_executable(count main.cpp)
target_link_libraries(count PRIVATE counter)
