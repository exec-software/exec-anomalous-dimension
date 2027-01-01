# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Exercise per-occurrence startup and file transfer without binutils or QEMU."""
from base64 import b64encode
from hashlib import sha256
import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import MagicMock, patch

from loader import batch, program
from transcript import encode, event
from vessel_loader import LaunchInputs, exchange, has_startup, launch, program_markers, uses_fp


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


def writable():
    data = executable()
    struct.pack_into('<Q', data, 136, 0x600000021000)
    struct.pack_into('<Q', data, 864, 96)
    for offset, symbol in [(1072, b'anomalous_ny_vessel_expanded\0'),
                           (1096, b'__dimension_writable_v1\0')]:
        start = struct.unpack_from('<Q', data, 928)[0]
        data[1200 + start:1200 + start + len(symbol)] = symbol
        struct.pack_into('<Q', data, 928, start + len(symbol))
        struct.pack_into('<IBBHQQ', data, offset, start, 0x10, 0, 0xfff1, 1, 0)
    return bytes(data)


class WritableLaunch(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        self.disk, self.app, self.log, self.saved, self.seed = [
            root / name for name in ('disk', 'app', 'log', 'saved bytes', 'seed')]
        self.disk.write_bytes(b'disk')
        self.app.write_bytes(writable())
        self.log.write_bytes(b'previous transcript')
        self.saved.write_bytes(b'previous file')
        self.seed.write_bytes(b'seed\0\xff')
        self.prefix = ['--transcript', str(self.log), '--sha256', sha256(b'disk').hexdigest(),
                       str(self.disk)]
        patcher = patch('vessel_run.DISK_BYTES', 4)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_binary_stdout_grant_has_no_guest_path(self):
        options = LaunchInputs()
        options.add('--stdout-file', iter([str(self.saved)]))
        self.assertEqual(options.encode(writable()), b'DMS1' + bytes(6) + bytes([2, 0]))
        with self.assertRaisesRegex(ValueError, 'at most one'):
            options.add('--output', iter(['named', str(self.saved)]))
        other = LaunchInputs()
        other.add('--output', iter(['named', str(self.saved)]))
        with self.assertRaisesRegex(ValueError, 'at most one'):
            other.add('--stdout-file', iter([str(self.saved)]))

    def test_writable_marker_requires_expanded_startup(self):
        options = LaunchInputs()
        options.add('--output', iter(['report', str(self.saved)]))
        self.assertEqual(options.encode(writable()), b'DMS1\0\0\0\0\0\0\1\0report\0')
        self.assertIsNone(LaunchInputs().encode(writable()))
        for data in (executable(), executable(marker=False), program(64, 3, layout='expanded')):
            with self.assertRaisesRegex(ValueError, '--writable'):
                options.encode(data)
        for offset, fmt, value in [(136, 'Q', 0x600000009000), (1048, 'I', 0), (1072, 'I', 0),
                                   (1096, 'I', 0), (1100, 'B', 0x11), (1100, 'B', 0x20),
                                   (1101, 'B', 1), (1102, 'H', 1), (1104, 'Q', 2), (1112, 'Q', 1)]:
            data = bytearray(writable())
            struct.pack_into('<' + fmt, data, offset, value)
            with self.subTest(offset=offset, value=value), self.assertRaises(ValueError):
                options.encode(data)
        data = bytearray(writable())
        struct.pack_into('<Q', data, 864, 120)
        data[1120:1144] = data[1096:1120]
        with self.assertRaisesRegex(ValueError, 'writable marker'):
            options.encode(data)

    def test_seed_bytes_and_startup_limits(self):
        options = LaunchInputs()
        name = b'\xff' * 255
        options.add('--file', iter([os.fsdecode(name), str(self.seed)]))
        options.add('--output', iter([os.fsdecode(name), str(self.saved)]))
        self.seed.write_bytes(bytes(4096))
        expected = (b'DMS1\0\0\0\0\1\0\1\0' + name + b'\0' + struct.pack('<I', 4096) +
                    bytes(4096) + name + b'\0')
        self.assertEqual(options.encode(writable()), expected)
        self.seed.write_bytes(bytes(4097))
        with self.assertRaisesRegex(ValueError, '4096'):
            options.encode(writable())
        other = LaunchInputs()
        other.add('--output', iter(['o', str(self.saved)]))
        other.add('--input', iter([str(self.seed)]))
        self.seed.write_bytes(bytes(65536 - 24))
        self.assertEqual(len(other.encode(writable())), 65536)
        self.seed.write_bytes(bytes(65536 - 23))
        with self.assertRaisesRegex(ValueError, '65536'):
            other.encode(writable())

    @patch('vessel_loader.session')
    def test_preflight_checks_entire_batch_and_output_aliases(self, boot):
        hard = self.seed.with_name('hard')
        os.link(self.seed, hard)
        link = self.seed.with_name('soft')
        link.symlink_to(self.saved)
        app = str(self.app)
        output = ['--output', 'out', str(self.saved)]
        for args in (['--output'], ['--output', ''], ['--output', 'input', self.saved],
                     ['--output', 'x' * 256, self.saved], ['--output', 'x', '--input'],
                     [*output, *output], [*output, app, *output]):
            with self.subTest(args=args), self.assertRaises(ValueError):
                launch([*self.prefix, *map(str, args), app])
        for path in (self.disk, self.app, self.log, self.seed, hard, link, self.seed.parent):
            with self.subTest(path=path), self.assertRaises(ValueError):
                launch([*self.prefix, '--output', 'out', str(path), app, '--input', str(self.seed), app])
        boot.assert_not_called()
        self.assertEqual(self.saved.read_bytes(), b'previous file')
        self.assertEqual(self.log.read_bytes(), b'previous transcript')

    def emulate(self, writes, *, code=0, later=0, vm_status=33, trailing=b''):
        # Run the real session and transcript verifier. The same ELF occurs
        # three times. Only occurrence two has a writable grant.
        app = self.app.read_bytes()
        _, rows = batch((app, 0, [b'DMO1=0000']), (app, code, writes), (app, later, [b'DMO1+end']))
        rows[7]['max_file_bytes'] = 262144
        for row in rows:
            if row['event'] == 'kernel.console_vessel.ready':
                row['layout'] = 'expanded'
        pos = next(i for i, row in enumerate(rows) if row['event'] == 'kernel.console_loader.request'
                   and row['index'] == 2)
        frame = b'DMS1\0\0\0\0\1\0\1\0o\0\6\0\0\0seed\0\xffo\0'
        rows.insert(pos + 1, event('kernel.console_loader.input_requested', index=2,
                                   max_bytes=65536, recipient=sha256(app).hexdigest()))
        rows.insert(pos + 3, event('kernel.console_loader.input_ready', index=2, source_released=True,
                                   bytes=len(frame), sha256=sha256(frame).hexdigest()))
        raw = encode(rows)
        host, uart = MagicMock(), MagicMock()
        host.recv.side_effect = [raw + trailing, b'']
        with patch('vessel_loader.socket.socketpair', return_value=(host, uart)), \
                patch('vessel_loader.subprocess.Popen') as popen:
            popen.return_value.__enter__.return_value.wait.return_value = vm_status
            result = launch([*self.prefix, str(self.app), '--output', 'o', str(self.saved),
                             '--file', 'o', str(self.seed), str(self.app), str(self.app)])
        self.assertEqual(self.log.read_bytes(), raw)
        self.assertEqual(self.seed.read_bytes(), b'seed\0\xff')
        return result

    def test_binary_output_is_bound_to_one_occurrence(self):
        for size in (0, 1, 2, 3, 372, 373, 4096):
            data = (bytes(range(256)) * 16)[:size]
            chunks = [b'DMO1+' + b64encode(data[i:i + 372]) for i in range(0, size, 372)]
            writes = [b'before', *chunks, f'DMO1={size:04x}'.encode(), b'after']
            with self.subTest(size=size):
                self.assertEqual(self.emulate(writes), (b'DMO1=0000beforeafterDMO1+end', 0))
                self.assertEqual(self.saved.read_bytes(), data)

    def test_invalid_output_or_session_preserves_both_files(self):
        chunk = b'DMO1+QQ=='
        end = b'DMO1=0001'
        for writes in ([], [chunk], [end], [b'DMO1=000A'], [b'DMO1=0000\n'],
                       [b'DMO1=0000', b'DMO1=0000'], [chunk, end, chunk], [end, chunk],
                       [chunk, b'ordinary', end], [b'DMO1+QR==', end], [b'DMO1+QQ=', end],
                       [b'DMO1+!!==', end], [b'DMO1+QQ==\n', end], [chunk, b'DMO1=0002'],
                       [chunk, b'DMO1+' + b64encode(bytes(372)), b'DMO1=0175'],
                       [b'DMO1+' + b64encode(bytes(373)), b'DMO1=0175'],
                       [b'DMO1+' + b64encode(bytes(372))] * 11 + [b'DMO1+AAAAAAA=', b'DMO1=1001']):
            with self.subTest(writes=writes), self.assertRaises(ValueError):
                self.emulate(writes)
        for options in ({'trailing': b'!'}, {'vm_status': 34}):
            with self.assertRaises(ValueError):
                self.emulate([chunk, end], **options)
        self.assertEqual(self.saved.read_bytes(), b'previous file')
        self.assertEqual(self.log.read_bytes(), b'previous transcript')

    def test_failed_task_or_later_failure_discards_output_only(self):
        writes = [b'DMO1+QQ==', b'DMO1=0001']
        self.assertEqual(self.emulate([writes[0], b'abort'], code=70), (b'DMO1=0000abortDMO1+end', 70))
        self.assertEqual(self.emulate(writes, later=-37), (b'DMO1=0000DMO1+end', -37))
        self.assertEqual(self.saved.read_bytes(), b'previous file')


if __name__ == '__main__':
    unittest.main()
