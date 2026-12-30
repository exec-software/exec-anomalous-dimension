# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Exercise per-occurrence C startup framing without binutils or QEMU."""
from hashlib import sha256
import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch

from loader import batch, program
from vessel_loader import exchange, has_startup, launch, program_markers, uses_fp


def executable(*, marker=True):
    # Both fixtures contain the marker string. Only a reference from a
    # well-formed global ABS symbol may change the meaning of --input.
    data = bytearray(program(64, 42))
    data[4:7] = b'\x02\x01\x01'
    struct.pack_into('<HHI', data, 16, 2, 62, 1)
    struct.pack_into('<Q', data, 40, 512)
    struct.pack_into('<6H', data, 52, 64, 56, 2, 64, 8, 7)
    names = b'\0.symtab\0.strtab\0.shstrtab\0'
    strings = b'\0__dimension_startup_v1\0other\0'
    data[1200:1200 + len(strings)] = strings
    data[1300:1300 + len(names)] = names
    for index, label, kind, offset, size, link, stride in [
        (5, b'.symtab', 2, 1024, 48, 6, 24),
        (6, b'.strtab', 3, 1200, len(strings), 0, 0),
        (7, b'.shstrtab', 3, 1300, len(names), 0, 0),
    ]:
        struct.pack_into('<IIQQQQIIQQ', data, 512 + index * 64, names.index(label), kind,
                         0, 0, offset, size, link, 1, 1, stride)
    name = 1 if marker else strings.index(b'other')
    struct.pack_into('<IBBHQQ', data, 1048, name, 0x10, 0, 0xfff1, 1, 0)
    return data


class StartupMarker(unittest.TestCase):
    def test_only_the_static_absolute_symbol_opts_in(self):
        self.assertTrue(has_startup(executable()))
        self.assertFalse(has_startup(executable(marker=False)))
        self.assertFalse(has_startup(program(10, 1)))
        for offset, fmt, value in [
            (4, 'B', 1), (18, 'H', 183), (40, 'Q', 2**64 - 1), (58, 'H', 63),
            (60, 'H', 7), (62, 'H', 6), (832, 'I', 0), (836, 'I', 11),
            (856, 'Q', 2**64 - 1), (864, 'Q', 47), (872, 'I', 7), (888, 'Q', 0),
            (920, 'Q', 4150), (1024, 'B', 1), (1048, 'I', 4096),
            (1052, 'B', 0), (1052, 'B', 0x20), (1052, 'B', 0x11), (1053, 'B', 2),
            (1054, 'H', 1), (1056, 'Q', 2), (1064, 'Q', 1), (1200, 'B', 65),
        ]:
            data = executable()
            struct.pack_into('<' + fmt, data, offset, value)
            with self.subTest(offset=offset, value=value), self.assertRaises(ValueError):
                has_startup(data)
        data = executable()
        struct.pack_into('<Q', data, 864, 72)
        data[1072:1096] = data[1048:1072]
        with self.assertRaisesRegex(ValueError, 'startup marker'):
            has_startup(data)


class CpuProfile(unittest.TestCase):
    def binding(self, version=2):
        data = executable()
        struct.pack_into('<Q', data, 136, 0x600000009000)
        name = b'anomalous_ny_vessel_large\0'
        start = struct.unpack_from('<Q', data, 928)[0]
        data[1200 + start:1200 + start + len(name)] = name
        struct.pack_into('<Q', data, 928, start + len(name))
        struct.pack_into('<Q', data, 864, 72)
        struct.pack_into('<IBBHQQ', data, 1072, start, 0x10, 0, 0xfff1, version, 0)
        return data

    def test_cpu_binding_is_independent_of_startup(self):
        self.assertEqual(program_markers(self.binding(1)), (True, False))
        self.assertEqual(program_markers(self.binding()), (True, True))
        with self.assertRaisesRegex(ValueError, 'one CPU profile'):
            uses_fp([self.binding(1), self.binding()])
        for offset, fmt, value in [(136, 'Q', 0x600000021000), (1076, 'B', 0),
                                   (1078, 'H', 1), (1080, 'Q', 0), (1080, 'Q', 3)]:
            data = self.binding()
            struct.pack_into('<' + fmt, data, offset, value)
            with self.subTest(offset=offset, value=value), self.assertRaises(ValueError):
                program_markers(data)

    def test_profile_must_match_before_sending_task_count(self):
        programs, rows = batch((bytes(self.binding()), 0, []))
        rows[10]['layout'] = 'large'
        for profile in (None, 'unsupported'):
            if profile:
                rows[7]['cpu_profile'] = profile
            with self.assertRaisesRegex(ValueError, 'x87/SSE2'):
                exchange(iter(rows).__next__, self.fail, programs)
        rows[7]['cpu_profile'] = 'x87_sse2'
        self.assertEqual(exchange(iter(rows).__next__, lambda _: None, programs), (b'', 0))
        with self.assertRaisesRegex(ValueError, 'field set'):
            exchange(iter(rows).__next__, self.fail, [bytes(self.binding(1))])


class StartupLaunch(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        self.disk, self.app, self.legacy, self.file, self.report = [
            root / name for name in ('disk', 'new', 'old', 'file with spaces', 'report')]
        self.disk.write_bytes(b'disk')
        self.app.write_bytes(executable())
        self.legacy.write_bytes(executable(marker=False))
        self.file.write_bytes(b'DMS1\0\xffEND1')
        self.report.write_bytes(b'previous')
        self.prefix = ['--sha256', sha256(b'disk').hexdigest(), str(self.disk)]
        patcher = patch('vessel_loader.session', return_value=((b'ok', 0), b'log'))
        self.boot = patcher.start()
        self.addCleanup(patcher.stop)
        patcher = patch('vessel_run.DISK_BYTES', 4)
        patcher.start()
        self.addCleanup(patcher.stop)

    def selected(self, *items):
        self.boot.reset_mock()
        self.assertEqual(launch([*self.prefix, *map(str, items)]), (b'ok', 0))
        self.boot.assert_called_once()
        return self.boot.call_args.args[2]

    def test_exact_bytes_and_no_implicit_inheritance(self):
        raw = self.file.read_bytes()
        header = b'DMS1\x02\0\x02\0\x02\0\0\0'
        values = b'--flag\0\0M=a=b\0_X=\0'
        files = b''.join(label + b'\0' + struct.pack('<I', len(raw)) + raw
                         for label in (b'cfg/settings', b'input'))
        with patch.dict(os.environ, {'INHERITED': 'never copy'}):
            self.assertEqual(self.selected(
                '--arg', '--flag', '--file', 'cfg/settings', self.file, '--env', 'M=a=b',
                '--arg', '', '--env', '_X=', '--input', self.file, self.app,
                self.app, '--input', self.file, self.legacy, '--arg', 'two words', self.app),
                [header + values + files, None, raw, b'DMS1\1\0\0\0\0\0\0\0two words\0'])

    def test_absent_empty_and_binary_input_are_distinct(self):
        for raw in (b'', b'DMS1\1\0\0\0\0\0\0\0other\0', bytes(range(256))):
            self.file.write_bytes(raw)
            expected = b'DMS1\0\0\0\0\1\0\0\0input\0' + struct.pack('<I', len(raw)) + raw
            self.assertEqual(self.selected(self.app, '--input', self.file, self.app,
                                           '--input', self.file, self.legacy), [None, expected, raw])

    def test_limits_and_filesystem_bytes(self):
        self.file.write_bytes(bytes(65536))
        self.assertEqual(self.selected('--input', self.file, self.legacy), [bytes(65536)])
        with self.assertRaises(ValueError):
            self.selected('--input', self.file, self.app)
        self.file.write_bytes(bytes(65536 - 22))
        self.assertEqual(len(self.selected('--input', self.file, self.app)[0]), 65536)
        self.file.write_bytes(b'')
        args = ['--arg', ''] * 63
        env = [token for i in range(32) for token in ('--env', f'N{i}=')]
        files = [token for i in range(7) for token in ('--file', str(i), self.file)]
        parts = [*args, *env, *files, '--input', self.file]
        frame = self.selected(*parts, self.app)[0]
        self.assertEqual(frame[:12], struct.pack('<4sHHHH', b'DMS1', 63, 32, 8, 0))
        for extra in (['--arg', ''], ['--env', 'X='], ['--file', 'last', self.file]):
            with self.assertRaises(ValueError):
                self.selected(*parts, *extra, self.app)
        raw = b'\xff\xc3\xa9'
        frame = self.selected('--arg', os.fsdecode(raw), '--file', 'x' * 255, self.file, self.app)[0]
        self.assertEqual(frame[12:], raw + b'\0' + b'x' * 255 + bytes(5))
        self.assertEqual(len(self.selected('--arg', 'x' * (65536 - 13), self.app)[0]), 65536)

    def test_preflight_rejects_the_whole_batch_and_preserves_previous_output(self):
        for options in (
                ['--arg'], ['--arg', 'x\0y'], ['--arg', 'x' * (65536 - 12)],
                ['--env', 'MISSING'], ['--env', '=value'], ['--env', '9BAD=value'],
                ['--env', 'A-B=2'], ['--env', 'A=x\0y'], ['--env', 'A=private', '--env', 'A=1'],
                ['--file', ''], ['--file', 'x' * 256, self.file], ['--file', 'input', self.file],
                ['--file', 'x', self.file, '--file', 'x', self.file], ['--file', 'x', '/dev/null'],
                ['--input', self.file, '--input', self.file], ['--file', 'x', '--input'],
                ['--arg', 'private', self.legacy], ['--env', 'A=private', self.legacy],
                ['--file', 'x', self.file, self.legacy]):
            with self.subTest(option=options[0]), self.assertRaises(ValueError) as caught:
                launch(['--transcript', str(self.report), *self.prefix,
                        str(self.app), *map(str, options), str(self.app)])
            self.assertNotIn('private', str(caught.exception))
        for path in (self.disk, self.app, self.file):
            with self.assertRaisesRegex(ValueError, 'replace input'):
                launch(['--transcript', str(path), *self.prefix,
                        '--file', 'x', str(self.file), str(self.app)])
        self.boot.assert_not_called()
        self.assertEqual(self.report.read_bytes(), b'previous')


if __name__ == '__main__':
    unittest.main()
