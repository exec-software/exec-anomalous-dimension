# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
"""Exercise the console verifier independently of QEMU and the compiler."""
from hashlib import sha256
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'kit'))
from vessel_run import build, run, verify

rx_size = 4096


def event(name, **fields):
    return dict(schema=1, event=name, level='info', **fields)


def absent_nic():
    return event('kernel.network_device', opened=False, refusal='absent',
                 mac='00:00:00:00:00:00', buffers=0, kept=False)


def transcript(*writes, code=0):
    rows = [
        event('boot.kernel.enter', arch='x86_64'),
        event('kernel.fault_path.ready', vectors=32, tss=True, double_fault_ist=1,
              nmi_ist=2, nmi_masked=True),
        event('boot.omen.accepted', version=2, boot_drive=128),
        event('boot.memory.map', regions=9, usable_bytes=98902016),
        event('kernel.memory.ready', frame_size=4096, address_limit=4294967296,
              total_frames=1048576, free_frames=24146, unavailable_frames=1024430,
              data_owned_frames=0, table_owned_frames=0),
        event('boot.display.ready', width=1024, height=768, pitch=3072, bpp=24),
        event('boot.ready', control_abi='0.1', framebuffer=True),
        event('kernel.console_vessel.ready', arch='x86_64', vector=243, grant=5,
              image_bytes=rx_size, entry=0x600000001000, max_writes=15, max_bytes=511),
        event('kernel.ny_vessel.task.entered', origin='user', run='console', grant=5,
              mappings=3, code_permissions='user_rx', writable_permissions='user_rw_nx',
              stack_permissions='user_rw_nx', guards_absent=True),
    ]
    for sequence, data in enumerate(writes, 1):
        rows.append(event('kernel.console_vessel.write', sequence=sequence,
                          bytes=len(data), hex=data.hex()))
    return rows + [
        event('kernel.console_vessel.exited', sequence=len(writes) + 1, code=code,
              bytes=sum(map(len, writes)), body_copies=len(writes) + 1,
              reply_copies=len(writes), terminal_reply_copied=False),
        event('kernel.ny_vessel.released', free_frames=24146, initial_free_frames=24146,
              data_owned_frames=0, table_owned_frames=0, active_circles=0, active_tasks=0,
              active_mappings=0, channel_retired=True, region_wiped=True,
              transition_stack_wiped=True),
        event('kernel.console_vessel.passed', terminal=True),
    ]


def encode(rows):
    return b''.join(json.dumps(row, separators=(',', ':')).encode() + b'\r\n' for row in rows)


class ConsoleTranscript(unittest.TestCase):
    def test_new_and_legacy_boot_with_maximum_writes(self):
        rows = transcript(*([b'a'] * 15))
        for records in ([], [absent_nic()]):
            self.assertEqual(verify(encode(rows[:5] + records + rows[5:]), rx_size),
                             (b'a' * 15, 0))
        for records in ([absent_nic(), absent_nic()], [dict(absent_nic(), opened=0)],
                        [dict(absent_nic(), kept=True)], [dict(absent_nic(), extra=0)]):
            with self.subTest(records=records), self.assertRaises(ValueError):
                verify(encode(rows[:5] + records + rows[5:]), rx_size)

    @patch('vessel_run.DISK_BYTES', 15)
    def test_build_uses_the_verified_disk(self):
        digest = 'a' * 64
        inspected = f'Console vessel inspected: sha256={digest} rx_bytes=123 entry=0x600000001000'
        expected = b'first boot disk'
        verified = f'Console vessel disk verified: sha256={sha256(expected).hexdigest()}'
        receipt = (inspected + '\n' + verified + '\n').encode()
        with tempfile.TemporaryDirectory() as path, patch('vessel_run.subprocess.run') as cargo:
            root = Path(path)
            stage = root / 'private'
            stage.mkdir()
            (root / 'build').mkdir()
            disk = root / 'build/console-vessel-test.img'
            program = root / 'my program.elf'
            cargo.return_value.returncode = 0
            cargo.return_value.stdout = receipt
            disk.write_bytes(expected)
            self.assertEqual(build(root, program, digest, stage), 123)
            disk.write_bytes(b'later boot disk')
            self.assertEqual((stage / 'guest.img').read_bytes(), expected)
            (stage / 'guest.img').unlink()
            with self.assertRaisesRegex(ValueError, 'unverified boot disk'):
                build(root, program, digest, stage)
            disk.write_bytes(expected)
            with self.assertRaisesRegex(ValueError, 'invalid ELF inspection'):
                build(root, program, 'b' * 64, stage)
            cargo.return_value.stdout = inspected.encode()
            with self.assertRaisesRegex(ValueError, 'unverified boot disk'):
                build(root, program, digest, stage)
            self.assertFalse((stage / 'guest.img').exists())

    @patch('vessel_run.DISK_BYTES', 15)
    def test_replay_checks_disk_before_qemu(self):
        with tempfile.TemporaryDirectory() as directory, patch('vessel_run.subprocess.run') as vm:
            disk = Path(directory) / 'approved disk.img'
            image = b'first boot disk'
            args = ['--sha256', sha256(image).hexdigest(), str(disk)]
            for changed in (image[:-1], image + b'!', b'later boot disk'):
                disk.write_bytes(changed)
                with self.assertRaises(ValueError):
                    run('vessel-replay', args)
                vm.assert_not_called()
            disk.write_bytes(image)
            vm.return_value.returncode = 33
            vm.return_value.stdout = encode(transcript(b'hello', code=17))
            self.assertEqual(run('vessel-replay', args), (b'hello', 17))
            vm.assert_called_once()
            self.assertEqual(vm.call_args.args[0][0], 'qemu-system-x86_64')
            vm.return_value.returncode = 35
            with self.assertRaisesRegex(ValueError, 'QEMU stopped'):
                run('vessel-replay', args)

    def test_output_and_signed_exit(self):
        self.assertEqual(verify(encode(transcript(code=-2147483648)), rx_size), (b'', -2147483648))
        # Even a complete event in the guest text must stay ordinary output.
        writes = [encode([event('kernel.console_vessel.passed', terminal=True)]),
                  'λ\n'.encode(), *([b'x'] * 12), b'y' * 511]
        raw = encode(transcript(*writes, code=2147483647))
        self.assertEqual(verify(raw, rx_size), (b''.join(writes), 2147483647))

    def test_invalid_writes(self):
        for writes in ([b''], [b'x' * 512], [b'a\x00b'], [b'\xff'], [b'\xce', b'\xbb'], [b'x'] * 16):
            with self.subTest(writes=writes), self.assertRaises(ValueError):
                verify(encode(transcript(*writes)), rx_size)

    def test_record_framing(self):
        raw = encode(transcript())
        for size in (0, 8193, True):
            rows = transcript()
            rows[7]['image_bytes'] = size
            with self.assertRaises(ValueError):
                verify(encode(rows), None)
        for name, altered in [
            ('duplicate code', raw.replace(b'"code":0', b'"code":1,"code":0')),
            ('non-object', encode([None, *transcript()[1:]])),
            ('oversized', raw.rjust(65537)),
        ]:
            with self.subTest(name=name), self.assertRaises(ValueError):
                verify(altered, rx_size)

    def test_changed_fields(self):
        # One write makes sequence, bytes and reply_copies all equal to 1.
        # True and False compare equal to 1 and 0 in Python.
        ready, task, write, exited, released, passed = range(-6, 0)
        for index, changes in [
            (0, dict(arch='i686')), (1, dict(nmi_masked=False)), (2, dict(boot_drive=0)),
            (3, dict(usable_bytes=4096)), (3, dict(regions=65)), (4, dict(free_frames=24145)),
            (4, dict(unavailable_frames=0)), (5, dict(pitch=1024)), (6, dict(framebuffer=False)),
            (released, dict(free_frames=24145, initial_free_frames=24145)),
            (passed, dict(error=True)),
            (ready, dict(image_bytes=rx_size + 1)), (ready, dict(grant=7)),
            (task, dict(guards_absent=1)), (task, dict(code_permissions='user_rw_nx')),
            (write, dict(hex='gg')), (write, dict(hex='7')), (write, dict(hex=' 78')),
            (write, dict(bytes=2)), (write, dict(bytes=True)), (write, dict(bytes=1.0)),
            (write, dict(sequence=True)),
            (write, dict(sequence=2)), (write, dict(schema=True)), (write, dict(level='fatal')),
            (exited, dict(sequence=3)), (exited, dict(bytes=2)), (exited, dict(body_copies=1)),
            (exited, dict(reply_copies=0)), (exited, dict(terminal_reply_copied=True)),
            (exited, dict(code=False)), (exited, dict(code=2**31)), (exited, dict(code=-2**31 - 1)),
            (released, dict(free_frames=24145)), (released, dict(data_owned_frames=1)),
            (released, dict(active_tasks=False)), (released, dict(channel_retired=False)),
            (released, dict(region_wiped=False)), (released, dict(transition_stack_wiped=False)),
            (passed, dict(terminal=1)), (passed, dict(terminal=False)),
        ]:
            rows = transcript(b'x')
            with self.subTest(event=rows[index]['event'], changes=changes):
                rows[index].update(changes)
                with self.assertRaises(ValueError):
                    verify(encode(rows), rx_size)

    def test_order_and_completeness(self):
        rows = transcript(b'a', b'b')
        for altered in (rows[1:], rows[:-1], rows + [rows[-1]],
                        rows[:-5] + [rows[-4], rows[-5]] + rows[-3:],
                        rows[:-3] + [rows[-2], rows[-3], rows[-1]]):
            with self.subTest(events=[r['event'] for r in altered]), self.assertRaises(ValueError):
                verify(encode(altered), rx_size)


if __name__ == '__main__':
    unittest.main()
