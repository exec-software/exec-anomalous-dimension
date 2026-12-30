/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 * Resolve DWARF against the actual final addresses. No debug bytes
 * enter a LOAD segment. Keep all other orphan checks in force.
 */
SECTIONS
{
    .debug_abbrev 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_abbrev) } :NONE
    .debug_info 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_info) } :NONE
    .debug_str_offsets 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_str_offsets) } :NONE
    .debug_str 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_str) } :NONE
    .debug_addr 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_addr) } :NONE
    .debug_frame 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_frame) } :NONE
    .debug_line 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_line) } :NONE
    .debug_line_str 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_line_str) } :NONE
    .debug_rnglists 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_rnglists) } :NONE
    .debug_loclists 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_loclists) } :NONE
    .debug_names 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_names) } :NONE
    .debug_ranges 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_ranges) } :NONE
    .debug_loc 0 : { INPUT_SECTION_FLAGS (!SHF_ALLOC) *(.debug_loc) } :NONE
}
