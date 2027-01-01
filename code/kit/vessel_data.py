# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Resolve writable initializers and startup arrays inside the approved LOADs."""
from pathlib import Path
import re
import struct
import subprocess
import sys


def unwind(binding, work):
    # Keep the original section name, two LOADs, and all size assertions.
    # Place tables before the usual wildcard so the initialized-data adapter
    # can still append its template. Constructor arrays stay first.
    original = binding.read_text()
    constants = '*(.rodata .rodata.* .lrodata .lrodata.*)'
    if original.count(constants) != 1:
        raise ValueError('unsupported Ny linker script for unwind tables')
    tables = '''
        KEEP(INPUT_SECTION_FLAGS (SHF_ALLOC & !SHF_WRITE & !SHF_TLS & !SHF_EXECINSTR)
             *(.gcc_except_table .gcc_except_table.*))
        . = ALIGN(8);
        __eh_frame_start = .;
        KEEP(INPUT_SECTION_FLAGS (SHF_ALLOC & !SHF_WRITE & !SHF_TLS & !SHF_EXECINSTR)
             *(.eh_frame .eh_frame.*))
        __eh_frame_end = .;
        __eh_frame_hdr_start = ABSOLUTE(0);
        __eh_frame_hdr_end = ABSOLUTE(0);
        '''
    (work / 'unwind.ld').write_text(original.replace(constants, tables + constants))


def constructors(binding, work):
    original = binding.read_text()
    header = '.rodata : ALIGN(16) {'
    if original.count(header) != 1:
        raise ValueError('unsupported Ny linker script for constructors')
    for line in (work / 'sizes').read_text(errors='surrogateescape').splitlines():
        parts = line.split()
        if not parts or not parts[0].startswith('.init_array'):
            continue
        match = re.fullmatch(r'[.]init_array(?:[.]([0-9]{1,5}))?', parts[0])
        if not match or int(match[1] or 65535) > 65535 or int(parts[1]) % 8:
            raise ValueError('invalid constructor section')
    # Keep the original constant wildcard last. The writable-data adapter
    # appends its template there. READONLY prevents GNU ld from inheriting
    # the input array's writable permissions and SHT_INIT_ARRAY type.
    head = '''.rodata (READONLY) : ALIGN(16) {
        __dimension_init_begin = .;
        KEEP(INPUT_SECTION_FLAGS (SHF_ALLOC & SHF_WRITE & !SHF_TLS & !SHF_EXECINSTR)
             *(SORT_BY_INIT_PRIORITY(.init_array.*)))
        KEEP(INPUT_SECTION_FLAGS (SHF_ALLOC & SHF_WRITE & !SHF_TLS & !SHF_EXECINSTR)
             *(.init_array))
        __dimension_init_end = .;
        '''
    (work / 'constructors.ld').write_text(original.replace(header, head))


def check_constructors(work):
    # Reject padding between array contributions and pointers outside
    # the compiled code. Inspect the final resolved bytes before publishing.
    symbols = {}
    for line in (work / 'linked.nm').read_bytes().splitlines():
        fields = line.split()
        if len(fields) >= 3:
            symbols[fields[0]] = fields[2]
    try:
        start = int(symbols[b'anomalous_ny_vessel_compiledcode_start'], 16)
        end = int(symbols[b'anomalous_ny_vessel_compiledcode_end'], 16)
        size = int(symbols[b'__dimension_init_end'], 16) - int(symbols[b'__dimension_init_begin'], 16)
    except KeyError as error:
        raise ValueError('missing constructor or compiled code bounds') from error
    table = work / 'constants.bin'
    subprocess.run(['objcopy', '--dump-section', f'.rodata={table}', work / 'vessel.elf',
                    work / 'check.elf'], check=True)
    data = table.read_bytes()[:size]
    if size <= 0 or size % 8 or len(data) != size or any(
            not start <= address < end for address, in struct.iter_unpack('<Q', data)):
        raise ValueError('invalid constructor array')


def check_rtti(elf):
    # A definition of _ZTI in a second object cannot repair a COMDAT
    # vtable selected from a file compiled without RTTI. Inspect the actual
    # pointers in the final image, including local and archive definitions.
    descriptors = {}
    tables = []
    for line in subprocess.check_output(['nm', '-PS', '--defined-only', elf]).splitlines():
        fields = line.split()
        if len(fields) == 4 and fields[0].startswith((b'_ZTI', b'_ZTV')):
            name, _, address, size = fields
            if name.startswith(b'_ZTI'):
                descriptors.setdefault(name[4:], set()).add(int(address, 16))
            else:
                tables.append((name[4:], int(address, 16), int(size, 16)))
    if not tables:
        return
    for line in subprocess.check_output(['objdump', '-h', elf]).splitlines():
        fields = line.split()
        if len(fields) >= 6 and fields[1] == b'.rodata':
            length, base, _, offset = (int(x, 16) for x in fields[2:6])
            break
    else:
        raise ValueError('missing constant section for C++ virtual tables')
    with elf.open('rb') as file:
        file.seek(offset)
        data = file.read(length)
    for name, address, size in tables:
        pos = address - base
        # Virtual base offsets may precede the descriptor. All address
        # points for a complete object share its type_info.
        if (pos < 0 or size % 8 or pos + size > len(data) or
                not any(ptr in descriptors.get(name, ()) for ptr, in
                        struct.iter_unpack('<Q', data[pos:pos + size]))):
            raise ValueError('compile every polymorphic C++ class with --rtti')


def maps(original):
    # Keep the binding's addresses, admission limits and forbidden sections
    # authoritative. Refuse an unfamiliar script instead of guessing its layout.
    constants = '*(.rodata .rodata.* .lrodata .lrodata.*)'
    image_end = 'anomalous_ny_vessel_image_end = .;'
    state_end = 'anomalous_ny_vessel_state_end = .;'
    if any(original.count(mark) != 1 for mark in (constants, image_end, state_end)):
        raise ValueError('unsupported Ny linker script for initialized data')
    data = '''
        __dimension_data_begin = .;
        INPUT_SECTION_FLAGS (SHF_ALLOC & SHF_WRITE & !SHF_TLS & !SHF_EXECINSTR)
            *(.data .data.* .ldata .ldata.*)
        __dimension_data_end = .;
        '''
    template = constants + ' __dimension_data_image = .;'
    # Keep any alignment padding *inside* the transferred span. Only the
    # temporary link has file-backed writable bytes. Account for the future
    # template in the image-end symbol so pointers to it also resolve correctly.
    stage = original.replace(constants, template).replace(
        state_end, '} :state\n    .seed ADDR(.bss) + SIZEOF(.bss) : {' + data + state_end
    ).replace(image_end, 'anomalous_ny_vessel_image_end = . + SIZEOF(.seed);')
    final = original.replace(constants, template + ' *(.dimension_seed)').replace(
        state_end, data + state_end
    ) + '''
ASSERT(anomalous_ny_vessel_image_end - __dimension_data_image ==
       __dimension_data_end - __dimension_data_begin, "initialized data extent changed")
'''
    return stage, final


def addresses(elf):
    # The section type changes from initialized data to BSS. All symbol
    # addresses used by static relocations must stay the same.
    lines = subprocess.check_output(['nm', '--defined-only', elf]).splitlines()
    return sorted((address, name) for address, _, name in
                  (line.split(maxsplit=2) for line in lines))


def link(binding, work, flags):
    stage_map, final_map = maps(binding.read_text())
    source = Path(__file__).with_name('vessel-data.S')
    startup = work / 'copy.o'
    subprocess.run(['as', '--64', '--fatal-warnings', '-o', startup, source], check=True)

    def build(name, script, *extra):
        path = work / (name + '.ld')
        path.write_text(script)
        elf = work / (name + '.elf')
        subprocess.run(['ld', '-T', path, '--wrap=__ny_entry', '-o', elf,
                        *flags, startup, *extra], check=True)
        return elf

    staged = build('stage', stage_map)
    seed = work / 'seed.bin'
    subprocess.run(['objcopy', '--dump-section', f'.seed={seed}', staged, work / 'copy.elf'],
                   check=True)
    if not seed.is_file() or not seed.stat().st_size:
        raise ValueError('missing initialized data')
    subprocess.run(['as', '--64', '--fatal-warnings', '-o', 'seed.o', '-'], cwd=work,
                   input=b'.section .dimension_seed,"a",@progbits\n.incbin "seed.bin"\n'
                         b'.section .note.GNU-stack,"",@progbits\n', check=True)
    final = build('vessel', final_map, work / 'seed.o')
    if addresses(staged) != addresses(final):
        raise ValueError('initialized data link changed symbol addresses')


if __name__ == '__main__':
    try:
        if sys.argv[1] == '--unwind':
            unwind(Path(sys.argv[2]), Path(sys.argv[3]))
        elif sys.argv[1] == '--init-array':
            constructors(Path(sys.argv[2]), Path(sys.argv[3]))
        elif sys.argv[1] == '--check-rtti':
            check_rtti(Path(sys.argv[2]))
        elif sys.argv[1] == '--check-init-array':
            check_constructors(Path(sys.argv[2]))
        else:
            link(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (OSError, ValueError) as error:
        sys.exit(f'dimension vessel-link: {error}')
