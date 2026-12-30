# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Exercise the serial loader handshake without an OS checkout or QEMU."""
from hashlib import sha256
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import MagicMock, patch

from transcript import absent_nic, event, transcript, encode, rx_size
from vessel_loader import exchange, launch, session, snapshot


def program(size, marker, *, layout='compact'):
    data = bytearray(4096 + size + 1)
    data[:4] = b'\x7fELF'
    struct.pack_into('<Q', data, 32, 64)
    struct.pack_into('<Q', data, 96, size)
    struct.pack_into('<Q', data, 136, {
        'compact': 0x600000003000, 'large': 0x600000009000, 'expanded': 0x600000021000,
    }[layout])
    data[-1] = marker  # Outside RX, still covered by the receipt.
    return bytes(data)


def batch(*runs):
    programs = [data for data, _, _ in runs]
    rows = transcript()[:7]
    rows.append(event('kernel.console_loader.ready', transport='com1', approved=len(set(programs)),
                      max_programs=8, max_file_bytes=65536))
    for index, (data, code, writes) in enumerate(runs, 1):
        rows.append(event('kernel.console_loader.request', index=index))
        rows.append(event('kernel.console_loader.accepted', index=index, source_released=True,
                          input_bytes=len(data), sha256=sha256(data).hexdigest()))
        task = transcript(*writes, code=code)[7:-1]
        task[0]['image_bytes'] = struct.unpack_from('<Q', data, 96)[0]
        rows.extend(task)
    rows.append(event('kernel.console_loader.passed', terminal=True))
    return programs, rows


def upload(data):
    return b'ELF1' + struct.pack('<I', len(data)) + data + b'END1'


first = (program(rx_size, 1), 0, [b'first\n'])
silent = (program(rx_size - 1, 2), 0, [])


class LoaderExchange(unittest.TestCase):
    def test_order_repeats_and_first_nonzero_exit(self):
        # Guest bytes resembling a control event never request a delivery.
        text = encode([event('kernel.console_loader.request', index=99)])
        negative = (program(rx_size, 3), -37, [text, 'λ'.encode()])
        positive = (program(rx_size + 1, 4), 12, [b'last'])
        programs, rows = batch(first, negative, silent, first, positive)
        sent = []
        output, status = exchange(iter(rows).__next__, sent.append, programs)
        self.assertEqual(output, b'first\n' + text + 'λ'.encode() + b'first\nlast')
        self.assertEqual(status, -37)
        self.assertEqual(b''.join(sent), b'NYC1\x05\0\0\0' + b''.join(map(upload, programs)))

    def test_layout_is_independent_of_image_size(self):
        for size in (1, 8192, 8193, 32768, 32769):
            programs, rows = batch((program(size, 4, layout='large'), 0, []))
            with self.assertRaises(ValueError):
                exchange(iter(rows).__next__, lambda _: None, programs)
            rows[10]['layout'] = 'large'
            if size <= 32768:
                self.assertEqual(exchange(iter(rows).__next__, lambda _: None, programs), (b'', 0))
            else:
                with self.assertRaises(ValueError):
                    exchange(iter(rows).__next__, lambda _: None, programs)
        programs, rows = batch(first)
        rows[10]['layout'] = 'large'
        with self.assertRaises(ValueError):
            exchange(iter(rows).__next__, lambda _: None, programs)

    def test_catalog_capacity_is_separate_from_each_task_limit(self):
        for size in (1, 32768, 32769, 131072, 131073):
            data = program(size, 4, layout='expanded')
            programs, rows = batch((data, 0, []))
            with self.assertRaisesRegex(ValueError, 'expanded catalog'):
                exchange(iter(rows).__next__, self.fail, programs)
            rows[7]['max_file_bytes'] = 262144
            for wrong in ({}, {'layout': 'large'}):
                rows[10].update(wrong)
                with self.subTest(size=size, wrong=wrong), self.assertRaises(ValueError):
                    exchange(iter(rows).__next__, lambda _: None, programs)
            rows[10]['layout'] = 'expanded'
            if size <= 131072:
                self.assertEqual(exchange(iter(rows).__next__, lambda _: None, programs), (b'', 0))
            else:
                with self.assertRaises(ValueError):
                    exchange(iter(rows).__next__, lambda _: None, programs)

        programs, rows = batch(first)
        for limit in (65537, 262143, 262144.0, 262145):
            rows[7]['max_file_bytes'] = limit
            with self.subTest(limit=limit), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, self.fail, programs)
        rows[7]['max_file_bytes'] = 262144
        rows.insert(5, absent_nic())
        self.assertEqual(exchange(iter(rows).__next__, lambda _: None, programs), (b'first\n', 0))
        rows[5]['buffers'] = 1
        with self.assertRaises(ValueError):
            exchange(iter(rows).__next__, self.fail, programs)

    def test_exact_file_ceiling_per_layout_in_an_expanded_catalog(self):
        for layout, limit in [('compact', 65536), ('large', 65536), ('expanded', 262144)]:
            data = program(1, 4, layout=layout).ljust(limit, b'\0')
            programs, rows = batch((data, 0, []))
            rows[7]['max_file_bytes'] = 262144
            if layout != 'compact':
                rows[10]['layout'] = layout
            sent = []
            self.assertEqual(exchange(iter(rows).__next__, sent.append, programs), (b'', 0))
            self.assertEqual(sent[-1], upload(data))
            with self.assertRaisesRegex(ValueError, 'regular ELF'):
                exchange(iter(rows).__next__, self.fail, [data + b'x'])
            with self.assertRaisesRegex(ValueError, 'invalid task inputs'):
                exchange(self.fail, self.fail, programs, [bytes(65537)])

    def test_count_is_independent_of_catalog_size(self):
        for count in (1, 8):
            programs, rows = batch(*([silent] * count))
            sent = []
            self.assertEqual(exchange(iter(rows).__next__, sent.append, programs), (b'', 0))
            expected = b'NYC1' + struct.pack('<I', count) + upload(silent[0]) * count
            self.assertEqual(b''.join(sent), expected)
        for count in (0, 9):
            with self.subTest(count=count), self.assertRaises(ValueError):
                exchange(self.fail, self.fail, [silent[0]] * count)

    def test_impossible_program_header_offsets(self):
        for offset in (63, len(first[0]) - 55, 2**64 - 1):
            data = bytearray(first[0])
            struct.pack_into('<Q', data, 32, offset)
            programs, rows = batch((bytes(data), 0, []))
            with self.subTest(offset=offset), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, lambda _: None, programs)

    def test_no_premature_delivery(self):
        for changes in [dict(approved=0), dict(approved=9), dict(approved=True),
                        dict(transport='com2'), dict(max_file_bytes=65535), dict(max_programs=9)]:
            programs, rows = batch(first)
            rows[7].update(changes)
            sent = []
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, sent.append, programs)
            self.assertEqual(sent, [])
        for index in (0, 2, True):
            programs, rows = batch(first)
            rows[8]['index'] = index
            sent = []
            with self.subTest(index=index), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, sent.append, programs)
            self.assertEqual(b''.join(sent), b'NYC1\x01\0\0\0')

    def test_first_task_must_retire_before_second_upload(self):
        accepted, ready, entered, write, exited, released, request = range(9, 16)
        for index, changes in [
            (accepted, dict(index=2)), (accepted, dict(source_released=1)),
            (accepted, dict(source_released=False)),
            (accepted, dict(input_bytes=len(first[0]) - 1)),
            (accepted, dict(sha256=sha256(program(rx_size, 7)).hexdigest())),
            (ready, dict(image_bytes=rx_size - 1)), (entered, dict(mappings=4)),
            (write, dict(sequence=2)), (exited, dict(terminal_reply_copied=True)),
            (released, dict(active_mappings=1)), (released, dict(channel_retired=False)),
            (released, dict(free_frames=24145, initial_free_frames=24145)),
            (request, dict(index=1)),
        ]:
            programs, rows = batch(first, silent)
            rows[index].update(changes)
            sent = []
            with self.subTest(event=rows[index]['event'], changes=changes):
                with self.assertRaises(ValueError):
                    exchange(iter(rows).__next__, sent.append, programs)
                self.assertEqual(b''.join(sent), b'NYC1\x02\0\0\0' + upload(first[0]))

    def test_rejects_reordering_stale_receipts_and_false_completion(self):
        for left, right in [(8, 9), (10, 11), (13, 14), (14, 15)]:
            programs, rows = batch(first, silent)
            rows[left], rows[right] = rows[right], rows[left]
            with self.subTest(swapped=(left, right)), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, lambda _: None, programs)
        for index, changes in [(16, dict(sha256=sha256(first[0]).hexdigest())),
                               (17, dict(image_bytes=rx_size)), (-2, dict(region_wiped=False)),
                               (-1, dict(terminal=False)), (-1, dict(event='kernel.console_vessel.passed'))]:
            programs, rows = batch(first, silent)
            rows[index].update(changes)
            with self.subTest(index=index, changes=changes), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, lambda _: None, programs)


class LoaderInputs(unittest.TestCase):
    def attachment(self, blob):
        programs, rows = batch(first, silent)
        recipient = sha256(programs[0]).hexdigest()
        rows.insert(9, event('kernel.console_loader.input_requested', index=1,
                             max_bytes=65536, recipient=recipient))
        rows.insert(11, event('kernel.console_loader.input_ready', index=1,
                              bytes=len(blob), sha256=sha256(blob).hexdigest(),
                              source_released=True))
        return programs, rows

    def test_nonregular_input_is_refused_before_open(self):
        with patch('vessel_loader.os.open') as opened:
            with self.assertRaisesRegex(ValueError, 'regular input file'):
                snapshot(Path('/dev/null'), 0, 'input file')
            opened.assert_not_called()

    def test_only_selected_occurrence_receives_bytes(self):
        for data in (b'', b'\x00END1\xff', bytes(range(256)) * 256):
            programs, rows = self.attachment(data)
            sent = []
            self.assertEqual(exchange(iter(rows).__next__, sent.append, programs, [data, None]),
                             (b'first\n', 0))
            expected = b'INP1' + struct.pack('<II', len(data), 1)
            expected += sha256(first[0]).digest() + sha256(data).digest() + data + b'END1'
            self.assertEqual(sent, [b'NYC1\x02\0\0\0', b'ELF2' + upload(first[0])[4:],
                                    expected, upload(silent[0])])

    def test_no_input_sent_until_exact_recipient_confirmed(self):
        for change in [dict(index=True), dict(index=2), dict(max_bytes=65537),
                       dict(recipient=sha256(silent[0]).hexdigest()), dict(extra=True),
                       dict(event='kernel.console_loader.accepted')]:
            programs, rows = self.attachment(b'selected')
            rows[9].update(change)
            sent = []
            with self.subTest(change=change), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, sent.append, programs, [b'selected', None])
            self.assertEqual(len(sent), 2)
            self.assertEqual(sent[-1], b'ELF2' + upload(first[0])[4:])

    def test_receipt_must_match_before_next_upload(self):
        for change in [dict(index=2), dict(bytes=0), dict(sha256='a' * 64),
                       dict(source_released=1), dict(source_released=False)]:
            programs, rows = self.attachment(b'file')
            rows[11].update(change)
            sent = []
            with self.subTest(change=change), self.assertRaises(ValueError):
                exchange(iter(rows).__next__, sent.append, programs, [b'file', None])
            self.assertEqual(len(sent), 3)
            self.assertTrue(sent[-1].startswith(b'INP1'))

    @patch('vessel_run.DISK_BYTES', 4)
    def test_cli_input_is_local_to_one_selection(self):
        with tempfile.TemporaryDirectory() as tmp, patch('vessel_loader.session') as boot:
            root = Path(tmp)
            disk, elf, data = root / 'disk', root / 'a.elf', root / 'with spaces'
            disk.write_bytes(b'disk')
            elf.write_bytes(first[0])
            data.write_bytes(b'')
            args = ['--sha256', sha256(b'disk').hexdigest(), str(disk)]
            group = ['--input', str(data), str(elf)]
            for rest in (['--input'], group[:-1], ['--input', *group],
                         [*group, '--input'], ['--unknown', str(elf)], group * 9):
                with self.assertRaises(ValueError):
                    launch(args + rest)
            with self.assertRaisesRegex(ValueError, 'replace input'):
                launch(['--transcript', str(data), *args, *group])
            data.write_bytes(bytes(65537))
            with self.assertRaisesRegex(ValueError, 'regular input file'):
                launch(args + group)
            boot.assert_not_called()
            data.write_bytes(b'')
            boot.return_value = ((b'ok', 0), b'log')
            self.assertEqual(launch(args + [str(elf), *group, str(elf)]), (b'ok', 0))
            self.assertEqual(boot.call_args.args[2], [None, b'', None])


class LoaderSession(unittest.TestCase):
    @patch('vessel_loader.run_serial')
    def test_deadline_counts_each_delivery_and_its_input_once(self, run):
        elf = bytes(262144)
        snapshot = bytes(65536)
        for programs, inputs, seconds in [
            ([elf], None, 75), ([elf], [snapshot], 75),
            ([elf, elf], None, 94), ([elf, elf], [None, b'x'], 95),
            ([elf] * 8, [snapshot] * 8, 350),
        ]:
            session(Path('.'), programs, inputs)
            self.assertEqual(run.call_args.kwargs['timeout'], seconds)

    def emulate(self, programs, chunks, code):
        # Only the byte stream, EOF and debug-exit code come from QEMU.
        host, uart = MagicMock(), MagicMock()
        host.recv.side_effect = [*chunks, b'']
        with patch('vessel_loader.socket.socketpair', return_value=(host, uart)), \
                patch('vessel_loader.subprocess.Popen') as popen:
            vm = popen.return_value.__enter__.return_value
            vm.wait.return_value = code
            return session(Path('.'), programs)

    def test_fragmented_and_incomplete_sessions(self):
        programs, rows = batch(first)
        raw = encode(rows)
        result, log = self.emulate(programs, [raw[:2], raw[2:197], raw[197:]], 33)
        self.assertEqual(result, (b'first\n', 0))
        self.assertEqual(log, raw)
        for label, chunks, status in [
            ('trailing bytes', [raw + b'!'], 33),
            ('trailing record', [raw, raw], 33),
            ('no completion', [encode(rows[:-1])], 33),
            ('short final line', [raw[:-1]], 33),
            ('oversize', [b'x' * 2048], 33),
            ('invalid JSON', [b'[]\n'], 33),
            ('duplicate', [raw.replace(b'"code":0', b'"code":1,"code":0')], 33),
            ('wrong emulator exit', [raw], 35),
        ]:
            with self.subTest(label=label), self.assertRaises(ValueError):
                self.emulate(programs, chunks, status)

    @patch('vessel_run.DISK_BYTES', 4)
    def test_preflight_protects_inputs_and_previous_transcript(self):
        with tempfile.TemporaryDirectory() as tmp, patch('vessel_loader.session') as boot:
            disk, elf, report = [Path(tmp) / name for name in ('disk', 'program', 'report')]
            disk.write_bytes(b'disk')
            elf.write_bytes(first[0])
            report.write_bytes(b'previous')
            args = ['--sha256', sha256(b'disk').hexdigest(), str(disk), str(elf)]
            for output in [disk, elf]:
                with self.assertRaisesRegex(ValueError, 'replace input'):
                    launch(['--transcript', str(output), *args])
            for size in [0, 4096, 65537]:
                elf.write_bytes(bytes(size))
                with self.assertRaisesRegex(ValueError, 'regular ELF'):
                    launch(['--transcript', str(report), *args])
            boot.assert_not_called()
            self.assertEqual(report.read_bytes(), b'previous')


if __name__ == '__main__':
    unittest.main()
