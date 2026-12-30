# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Resolve writable initializers at their runtime addresses before embedding them."""
from pathlib import Path
import subprocess
import sys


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
        link(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
    except (OSError, ValueError) as error:
        sys.exit(f'dimension vessel-link: {error}')
