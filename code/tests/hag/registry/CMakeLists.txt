# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.22)
project(hag-registry LANGUAGES C CXX)

if(NOT EXISTS "${HAG_LEGACY}/hag/driver/registry.c")
    message(FATAL_ERROR "Set HAG_LEGACY to the extracted HAG legacy directory")
endif()

add_library(hag-dispatch STATIC "${HAG_LEGACY}/hag/driver/registry.c")
target_include_directories(hag-dispatch PRIVATE "${HAG_LEGACY}" include)
set_target_properties(hag-dispatch PROPERTIES ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/driver archive")

# Exercise an ordinary -L directory and -l name while retaining the
# dependency for initial builds and relinks after the archive changes.
add_executable(hag-registry main.cpp)
target_include_directories(hag-registry PRIVATE "${HAG_LEGACY}")
add_dependencies(hag-registry hag-dispatch)
set_property(TARGET hag-registry APPEND PROPERTY LINK_DEPENDS "$<TARGET_FILE:hag-dispatch>")
target_link_directories(hag-registry PRIVATE "$<TARGET_FILE_DIR:hag-dispatch>")
target_link_libraries(hag-registry PRIVATE -lhag-dispatch)
