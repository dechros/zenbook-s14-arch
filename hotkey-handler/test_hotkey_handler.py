#!/usr/bin/env python3
"""Tests for device-loss recovery in hotkey-handler.py.

Run: python3 -m unittest discover -s hotkey-handler -v
evdev and gpiod are replaced by fakes; no hardware is touched and no sleeping happens.
"""
import errno
import importlib.util
import os
import sys
import types
import unittest

EV_SYN, EV_KEY = 0, 1
KEY_LEFTMETA, KEY_DOT, KEY_P, KEY_F, KEY_F23, KEY_CAMERA = 125, 52, 25, 33, 193, 212
KEY_A, KEY_B, KEY_C = 30, 48, 46


class FakeClock:
    def __init__(self):
        self.now = 1000.0

    def __call__(self):
        return self.now


class FakeEvent:
    def __init__(self, type_, code, value):
        self.type, self.code, self.value = type_, code, value


class FakeUInput:
    created = []

    def __init__(self, caps, name):
        self.writes = []
        self.closed = False
        FakeUInput.created.append(self)

    def write(self, type_, code, value):
        self.writes.append((type_, code, value))

    def write_event(self, event):
        self.writes.append((event.type, event.code, event.value))

    def syn(self):
        pass

    def close(self):
        self.closed = True


class FakeDevice:
    """script items: (dt, [(type, code, value), ...]) or an OSError raised from read()."""

    _next_fd = 10

    def __init__(self, name, path, script, clock, appear_at=0.0):
        FakeDevice._next_fd += 1
        self.name, self.path, self.clock = name, path, clock
        self.fd = FakeDevice._next_fd
        self.script = list(script)
        self.appear_at = appear_at
        self.gone = False
        self.grabbed = False

    def grab(self):
        self.grabbed = True

    def ungrab(self):
        self.grabbed = False

    def close(self):
        pass

    def capabilities(self):
        return {EV_KEY: [KEY_A, KEY_B, KEY_C], EV_SYN: [0]}

    def read(self):
        item = self.script.pop(0)
        if isinstance(item, OSError):
            self.gone = True
            raise item
        dt, events = item
        self.clock.now += dt
        return [FakeEvent(*e) for e in events]


class StopLoop(Exception):
    pass


class FakeSelect:
    def __init__(self, registry):
        self.registry = registry  # fd -> FakeDevice, shared with the test

    def select(self, fds, _w, _x):
        ready = [fd for fd in fds if self.registry[fd].script]
        if not ready:
            raise StopLoop()
        return ready, [], []


def load_handler():
    evdev = types.ModuleType('evdev')
    evdev.ecodes = types.SimpleNamespace(
        EV_SYN=EV_SYN, EV_KEY=EV_KEY, KEY_LEFTMETA=KEY_LEFTMETA, KEY_DOT=KEY_DOT,
        KEY_P=KEY_P, KEY_F=KEY_F, KEY_F23=KEY_F23, KEY_CAMERA=KEY_CAMERA)
    evdev.UInput = FakeUInput
    evdev.InputDevice = None
    evdev.list_devices = None
    gpiod = types.ModuleType('gpiod')
    line = types.ModuleType('gpiod.line')
    line.Direction = types.SimpleNamespace(OUTPUT=1)
    line.Value = types.SimpleNamespace(ACTIVE=1, INACTIVE=0)
    gpiod.line = line
    gpiod.LineSettings = lambda **kw: None
    gpiod.request_lines = lambda *a, **kw: types.SimpleNamespace(set_value=lambda *a: None)
    sys.modules['evdev'] = evdev
    sys.modules['gpiod'] = gpiod
    sys.modules['gpiod.line'] = line

    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'hotkey-handler.py')
    spec = importlib.util.spec_from_file_location('hotkey_handler_under_test', path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod, evdev


class HotkeyRecoveryTest(unittest.TestCase):

    def setUp(self):
        self.mod, self.evdev = load_handler()
        self.clock = FakeClock()
        self.mod._clock = self.clock
        self.mod._sleep = lambda s: setattr(self.clock, 'now', self.clock.now + s)
        self.mod.read_state = lambda: True
        self.mod.user_logged_in = lambda: False
        FakeUInput.created = []
        self.present = []
        self.registry = {}
        self.evdev.list_devices = lambda: [
            d.path for d in self.present
            if not d.gone and self.clock.now >= d.appear_at]
        self.evdev.InputDevice = self._open

    def _open(self, path):
        for d in self.present:
            if d.path == path:
                return d
        raise OSError(errno.ENOENT, 'no such device')

    def _add(self, dev):
        self.present.append(dev)
        self.registry[dev.fd] = dev
        return dev

    def _run_main(self, wmi, kbd):
        self.mod.find_device = lambda name: wmi if name == self.mod.WMI_NAME else kbd
        self.mod.select = FakeSelect(self.registry)
        try:
            self.mod.main()
        except StopLoop:
            return 'stopped'
        except SystemExit as e:
            return e.code
        return 'returned'

    def test_loss_releases_held_key_regrabs_and_quiet_window_blocks_presses(self):
        wmi = self._add(FakeDevice(self.mod.WMI_NAME, '/dev/input/wmi', [], self.clock))
        kbd = self._add(FakeDevice(self.mod.KBD_NAME, '/dev/input/kbd', [
            (0.0, [(EV_KEY, KEY_A, 1)]),
            OSError(errno.ENODEV, 'No such device'),
        ], self.clock))
        # The rescan recreates the keyboard node 0.5 s after the old one vanished.
        new_kbd = self._add(FakeDevice(self.mod.KBD_NAME, '/dev/input/kbd2', [
            (0.1, [(EV_KEY, KEY_B, 1), (EV_KEY, KEY_B, 0)]),  # press dropped, release forwarded
            (2.0, [(EV_KEY, KEY_C, 1)]),                       # past the quiet window
        ], self.clock, appear_at=self.clock.now + 0.5))

        self.assertEqual(self._run_main(wmi, kbd), 'stopped')

        self.assertEqual(len(FakeUInput.created), 1, 'virtual keyboard must be created once')
        virt = FakeUInput.created[0]
        self.assertIn((EV_KEY, KEY_A, 0), virt.writes, 'held key must be released on loss')
        self.assertTrue(new_kbd.grabbed, 'new keyboard must be grabbed')
        self.assertNotIn((EV_KEY, KEY_B, 1), virt.writes, 'no press in quiet window')
        self.assertIn((EV_KEY, KEY_B, 0), virt.writes, 'release in quiet window is forwarded')
        self.assertIn((EV_KEY, KEY_C, 1), virt.writes, 'press after quiet window is forwarded')
        self.assertFalse(virt.closed)

    def test_device_never_returns_exits_1_and_closes_virtual_keyboard(self):
        wmi = self._add(FakeDevice(self.mod.WMI_NAME, '/dev/input/wmi', [], self.clock))
        kbd = self._add(FakeDevice(self.mod.KBD_NAME, '/dev/input/kbd', [
            OSError(errno.ENODEV, 'No such device'),
        ], self.clock))
        self.assertEqual(self._run_main(wmi, kbd), 1)
        self.assertTrue(FakeUInput.created[0].closed)

    def test_unrelated_oserror_still_raises(self):
        wmi = self._add(FakeDevice(self.mod.WMI_NAME, '/dev/input/wmi', [], self.clock))
        kbd = self._add(FakeDevice(self.mod.KBD_NAME, '/dev/input/kbd', [
            OSError(errno.EIO, 'I/O error'),
        ], self.clock))
        with self.assertRaises(OSError):
            self._run_main(wmi, kbd)


if __name__ == '__main__':
    unittest.main()
