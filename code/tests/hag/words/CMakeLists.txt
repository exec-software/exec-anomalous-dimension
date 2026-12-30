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

option(HAG_OBSERVE_USAGE "Build test-only Anomalous memory probes" OFF)
if(HAG_OBSERVE_USAGE)
    if(NOT CMAKE_CROSSCOMPILING)
        message(FATAL_ERROR "Memory probes require the Anomalous toolchain")
    endif()
    add_library(hag-observed-main OBJECT main.cpp)
    target_link_libraries(hag-observed-main PRIVATE hag-memory)
    target_compile_definitions(hag-observed-main PRIVATE
        main=hag_words_app hagArenaDestroy=observe_destroy)
    foreach(pattern IN ITEMS 165 90)
        add_executable(hag-usage-${pattern} usage.cpp $<TARGET_OBJECTS:hag-observed-main>)
        target_link_libraries(hag-usage-${pattern} PRIVATE hag-memory)
        target_compile_definitions(hag-usage-${pattern} PRIVATE STACK_PATTERN=${pattern})
        target_link_options(hag-usage-${pattern} PRIVATE --large)
    endforeach()
endif()
