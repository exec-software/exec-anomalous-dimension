# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
cmake_minimum_required(VERSION 3.22)
project(hag-snapshot LANGUAGES C)

if(NOT EXISTS "${HAG_LEGACY}/tools/hag-info/main.c")
    message(FATAL_ERROR "Set HAG_LEGACY to the extracted HAG legacy directory")
endif()
# The snapshot adapter owns anomalous_main and forwards to the tool's main.
# Leave the default main(void) adapter out of this project.
set(CMAKE_EXE_LINKER_FLAGS "")
add_executable(hag-snapshot "${HAG_LEGACY}/tools/hag-info/main.c" ../snapshot.c)
target_include_directories(hag-snapshot PRIVATE "${HAG_LEGACY}")
