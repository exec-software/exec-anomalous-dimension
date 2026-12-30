# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.22)
project(hag-words LANGUAGES C CXX)

if(NOT EXISTS "${HAG_LEGACY}/hag/memory/allocator.c" OR
   NOT EXISTS "${HAG_LEGACY}/hag/memory/allocator.h")
    message(FATAL_ERROR "Set HAG_LEGACY to the extracted HAG legacy directory")
endif()

add_library(hag-memory STATIC "${HAG_LEGACY}/hag/memory/allocator.c")
target_include_directories(hag-memory PUBLIC "${HAG_LEGACY}")
add_executable(hag-words main.cpp)
target_link_libraries(hag-words PRIVATE hag-memory)
if(CMAKE_CROSSCOMPILING)
    target_link_options(hag-words PRIVATE --large)
endif()
