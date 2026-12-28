# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Exercise the serial loader handshake without an OS checkout or QEMU."""
from hashlib import sha256
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import MagicMock, patch

from transcript import event, transcript, encode, rx_size
from vessel_loader import exchange, launch, session


def program(size, marker):
    data = bytearray(4096 + size + 1)
    data[:4] = b'\x7fELF'
    struct.pack_into('<Q', data, 32, 64)
    struct.pack_into('<Q', data, 96, size)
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



class LoaderSession(unittest.TestCase):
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
