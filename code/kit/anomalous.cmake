# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Use the same cross compiler and final link as the Dimension command line.
set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
set(CMAKE_FIND_ROOT_PATH "${CMAKE_CURRENT_LIST_DIR}/freestanding")
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
get_filename_component(_dimension "${CMAKE_CURRENT_LIST_DIR}/../../dimension" ABSOLUTE)
set(CMAKE_C_COMPILER "${_dimension}" cc)
option(ANOMALOUS_GNU_HEADERS "Use freestanding GNU C++ headers with Dimension" OFF)
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES ANOMALOUS_GNU_HEADERS)
list(REMOVE_DUPLICATES CMAKE_TRY_COMPILE_PLATFORM_VARIABLES)
set(CMAKE_CXX_COMPILER "${_dimension}" c++)
if(ANOMALOUS_GNU_HEADERS)
    # CMake caches the compiler's initial arguments across reconfiguration.
    # Select headers in the C++ recipes so changing the option rebuilds C++
    # objects and leaves the C compiler and the final link untouched.
    set(_dimension_cxx "<CMAKE_CXX_COMPILER> --libstdc++ <DEFINES> <INCLUDES> <FLAGS>")
    set(CMAKE_CXX_COMPILE_OBJECT "${_dimension_cxx} -o <OBJECT> -c <SOURCE>")
    set(CMAKE_CXX_CREATE_PREPROCESSED_SOURCE "${_dimension_cxx} -E <SOURCE> -o <PREPROCESSED_SOURCE>")
    set(CMAKE_CXX_CREATE_ASSEMBLY_SOURCE "${_dimension_cxx} -S <SOURCE> -o <ASSEMBLY_SOURCE>")
endif()
set(CMAKE_EXE_LINKER_FLAGS_INIT "--main-void")

# CMake's normal compiler identification tries an implicit hosted link.
# Query the actual target preprocessor and keep CMake's ABI/compile checks.
if(NOT DEFINED _anomalous_clang_version)
    execute_process(COMMAND "${_dimension}" cc -E -dM -
        INPUT_FILE /dev/null OUTPUT_VARIABLE _macros RESULT_VARIABLE _result)
    if(NOT _result EQUAL 0 OR NOT _macros MATCHES "#define __ANOMALOUS__ 1" OR
       NOT _macros MATCHES "#define __STDC_HOSTED__ 0")
        message(FATAL_ERROR "Expected the Dimension freestanding compiler")
    endif()
    foreach(_part MAJOR MINOR PATCHLEVEL)
        string(TOLOWER "${_part}" _key)
        if(NOT _macros MATCHES "#define __clang_${_key}__ ([0-9]+)")
            message(FATAL_ERROR "Missing Clang version component ${_key}")
        endif()
        set(_${_part} "${CMAKE_MATCH_1}")
    endforeach()
    set(_anomalous_clang_version "${_MAJOR}.${_MINOR}.${_PATCHLEVEL}")
endif()
foreach(_language C CXX)
    set(CMAKE_${_language}_COMPILER_ID_RUN TRUE)
    set(CMAKE_${_language}_COMPILER_ID Clang)
    set(CMAKE_${_language}_COMPILER_VERSION "${_anomalous_clang_version}")
    set(CMAKE_${_language}_COMPILER_FRONTEND_VARIANT GNU)
    set(CMAKE_${_language}_STANDARD_COMPUTED_DEFAULT 23)
    set(CMAKE_${_language}_EXTENSIONS_COMPUTED_DEFAULT OFF)
    set(CMAKE_${_language}_LINKER_DEPFILE_SUPPORTED FALSE)
    set(CMAKE_EXECUTABLE_SUFFIX_${_language} ".elf")
    set(CMAKE_${_language}_LINK_EXECUTABLE
        "\"${_dimension}\" vessel-link <LINK_FLAGS> -o <TARGET> <OBJECTS> <LINK_LIBRARIES>")
endforeach()
