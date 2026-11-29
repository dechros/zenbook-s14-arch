#!/usr/bin/env python3
import errno
import evdev
import signal
import gpiod
from gpiod.line import Direction, Value
import glob
import os
import select
import subprocess
import sys
import time

CAMERA_BIND       = '/sys/bus/usb/drivers/usb/bind'
CAMERA_UNBIND     = '/sys/bus/usb/drivers/usb/unbind'
CAMERA_USB        = '3-5'
CAMERA_STATE      = '/var/lib/hotkey-handler/camera_enabled'
GPIO_CHIP         = '/dev/gpiochip2'
GPIO_CLED         = 31

KBD_NAME          = 'AT Translated Set 2 keyboard'
WMI_NAME          = 'Asus WMI hotkeys'
# After the keyboard is re-grabbed, no new key press is forwarded for this long,
# so a press that happens during resume cannot reach the lock screen.
QUIET_SECONDS     = 1.5
REGRAB_TIMEOUT    = 10.0
REGRAB_POLL       = 0.2
# errno values meaning the input node is gone (i8042 rescan on resume, unplug).
GONE_ERRNOS       = (errno.ENODEV, errno.ENOENT, errno.EBADF)

# Indirected so tests can drive the timing without sleeping.
_clock = time.monotonic
_sleep = time.sleep

def log(msg):
    print(f'hotkey-handler: {msg}', flush=True)

def find_device_by_name(name):
    for path in evdev.list_devices():
        try:
            dev = evdev.InputDevice(path)
        except OSError:
            continue
        if dev.name == name:
            return dev
        dev.close()
    return None

def find_device(name):
    dev = find_device_by_name(name)
    if dev is None:
        raise RuntimeError(f'Input device not found: {name}')
    return dev

def wait_for_device(name):
    deadline = _clock() + REGRAB_TIMEOUT
    while True:
        dev = find_device_by_name(name)
        if dev is not None:
            return dev
        if _clock() >= deadline:
            return None
        _sleep(REGRAB_POLL)

class Relay:
    """Sends keys through the uinput keyboard and tracks which keys are down."""

    def __init__(self, uinput):
        self.uinput = uinput
        self.held = set()
        self.quiet_until = None

    def start_quiet_window(self):
        self.quiet_until = _clock() + QUIET_SECONDS

    def in_quiet_window(self):
        return self.quiet_until is not None and _clock() < self.quiet_until

    def key(self, code, value):
        """Synthetic key event. Presses are dropped during the quiet window."""
        if value != 0 and self.in_quiet_window():
            return
        self.uinput.write(evdev.ecodes.EV_KEY, code, value)
        self.uinput.syn()
        if value:
            self.held.add(code)
        else:
            self.held.discard(code)

    def forward(self, event):
        """Physical event passthrough. Key presses are dropped during the quiet window."""
        if event.type == evdev.ecodes.EV_KEY:
            if event.value != 0 and self.in_quiet_window():
                return
            if event.value:
                self.held.add(event.code)
            else:
                self.held.discard(event.code)
        self.uinput.write_event(event)

    def release_all(self):
        for code in list(self.held):
            self.uinput.write(evdev.ecodes.EV_KEY, code, 0)
        self.uinput.syn()
        self.held.clear()

def write_file(path, value):
    with open(path, 'w') as f:
        f.write(str(value))

def read_state():
    try:
        with open(CAMERA_STATE) as f:
            return f.read().strip() == '1'
    except:
        return True

def save_state(enabled):
    os.makedirs(os.path.dirname(CAMERA_STATE), exist_ok=True)
    with open(CAMERA_STATE, 'w') as f:
        f.write('1' if enabled else '0')

def user_logged_in():
    try:
        result = subprocess.run(
            ['loginctl', 'list-sessions', '--no-legend'],
            capture_output=True, text=True
        )
        for line in result.stdout.strip().split('\n'):
            parts = line.split()
            if len(parts) >= 3 and int(parts[1]) >= 1000 and os.path.exists(f'/run/user/{parts[1]}/bus'):
                return True
    except:
        pass
    return False

def find_wayland_display(uid):
    sockets = glob.glob(f'/run/user/{uid}/wayland-*')
    sockets = [os.path.basename(s) for s in sockets if not s.endswith('.lock')]
    return sockets[0] if sockets else 'wayland-0'

def run_as_user(cmd):
    try:
        result = subprocess.run(
            ['loginctl', 'list-sessions', '--no-legend'],
            capture_output=True, text=True
        )
        for line in result.stdout.strip().split('\n'):
            parts = line.split()
            if len(parts) >= 3:
                uid = parts[1]
                user = parts[2]
                if int(uid) < 1000 or not os.path.exists(f'/run/user/{uid}/bus'):
                    continue
                wayland_display = find_wayland_display(uid)
                env = {
                    'DBUS_SESSION_BUS_ADDRESS': f'unix:path=/run/user/{uid}/bus',
                    'WAYLAND_DISPLAY': wayland_display,
                    'XDG_SESSION_TYPE': 'wayland',
                    'QT_QPA_PLATFORM': 'wayland',
                    'QT_QPA_PLATFORMTHEME': 'kde',
                    'LANG': 'en_US.UTF-8',
                    'LANGUAGE': 'en_US:en',
                    'LC_ALL': 'en_US.UTF-8',
                    'PATH': f'/home/{user}/.npm-global/bin:/usr/local/bin:/usr/bin:/bin',
                    'HOME': f'/home/{user}',
                    'USER': user,
                    'LOGNAME': user,
                    'XDG_RUNTIME_DIR': f'/run/user/{uid}',
                    'XDG_DATA_DIRS': f'/home/{user}/.local/share:/usr/local/share:/usr/share',
                    'XDG_CONFIG_HOME': f'/home/{user}/.config',
                    'XDG_CONFIG_DIRS': f'/home/{user}/.config:/etc/xdg',
                }
                subprocess.Popen(
                    ['runuser', '-u', user, '--'] + cmd,
                    env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
                )
                break
    except:
        pass

def toggle_ai_terminal():
    run_as_user(['/usr/local/bin/toggle-ai-terminal.sh'])

def launch_emoji():
    run_as_user(['qdbus6', 'org.kde.kglobalaccel',
                 '/component/org_kde_plasma_emojier_desktop',
                 'org.kde.kglobalaccel.Component.invokeShortcut', '_launch'])

def launch_display_osd():
    run_as_user(['qdbus6', 'org.kde.kscreen.osdService',
                 '/org/kde/kscreen/osdService',
                 'org.kde.kscreen.osdService.showActionSelector'])
    run_as_user(['sh', '-c',
                 'sleep 3; qdbus6 org.kde.kscreen.osdService '
                 '/org/kde/kscreen/osdService '
                 'org.kde.kscreen.osdService.hideOsd'])

def launch_krunner():
    run_as_user(['qdbus6', 'org.kde.krunner', '/App',
                 'org.kde.krunner.App.display'])

def show_osd(icon, label):
    run_as_user(['qdbus6', 'org.kde.plasmashell', '/org/kde/osdService',
                 'org.kde.osdService.showText', icon, label])

def main():
    camera_enabled = read_state()

    cled = gpiod.request_lines(
        GPIO_CHIP,
        consumer='hotkey-handler',
        config={GPIO_CLED: gpiod.LineSettings(direction=Direction.OUTPUT)}
    )

    cled.set_value(GPIO_CLED, Value.ACTIVE if camera_enabled else Value.INACTIVE)

    dev_wmi = find_device(WMI_NAME)
    dev_kbd = find_device(KBD_NAME)
    dev_kbd.grab()
    caps = dev_kbd.capabilities()
    caps.pop(evdev.ecodes.EV_SYN, None)
    # Created once and kept for the life of the process, including across
    # keyboard rescans, so the desktop never sees the keyboard disappear.
    virt_kbd = evdev.UInput(caps, name='hotkey-handler-virtual-kbd')
    relay = Relay(virt_kbd)

    def release_and_exit(_signum=None, _frame=None):
        # Releasing held keys first stops a key from staying stuck down in the
        # desktop or lock screen when the service stops.
        relay.release_all()
        virt_kbd.close()
        if dev_kbd is not None:
            try:
                dev_kbd.ungrab()
            except OSError:
                pass
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, release_and_exit)
    signal.signal(signal.SIGINT, release_and_exit)
    devices = {dev_wmi.fd: dev_wmi, dev_kbd.fd: dev_kbd}
    meta_held = False
    meta_pending = False
    meta_swallowed = False

    while True:
        r, _, _ = select.select(list(devices.keys()), [], [])
        for fd in r:
            dev = devices[fd]
            try:
                batch = list(dev.read())
            except OSError as e:
                if e.errno not in GONE_ERRNOS:
                    raise
                name = KBD_NAME if dev is dev_kbd else WMI_NAME
                log(f'{name} lost ({e}), releasing held keys')
                del devices[fd]
                try:
                    dev.close()
                except OSError:
                    pass
                relay.release_all()
                meta_held = False
                meta_pending = False
                meta_swallowed = False
                if dev is dev_kbd:
                    dev_kbd = None
                started = _clock()
                new = wait_for_device(name)
                if new is None:
                    log(f'{name} did not return within {REGRAB_TIMEOUT}s, exiting')
                    virt_kbd.close()
                    raise SystemExit(1)
                if name == KBD_NAME:
                    try:
                        new.grab()
                    except OSError as e:
                        log(f're-grab of {name} failed ({e}), exiting')
                        new.close()
                        virt_kbd.close()
                        raise SystemExit(1)
                    dev_kbd = new
                    relay.start_quiet_window()
                    log(f're-grabbed {name} after {_clock() - started:.1f}s, '
                        f'quiet for {QUIET_SECONDS}s')
                devices[new.fd] = new
                break  # fd set changed, select again

            for event in batch:
                if dev is dev_kbd:
                    if event.type == evdev.ecodes.EV_KEY:
                        code = event.code
                        val = event.value

                        if code == evdev.ecodes.KEY_LEFTMETA:
                            if val == 1:
                                meta_held = True
                                meta_pending = True
                                meta_swallowed = False
                            elif val == 0:
                                if meta_pending:
                                    relay.key(evdev.ecodes.KEY_LEFTMETA, 1)
                                    meta_pending = False
                                if not meta_swallowed:
                                    relay.forward(event)
                                meta_held = False
                                meta_swallowed = False
                            continue

                        if code == evdev.ecodes.KEY_DOT and meta_held:
                            if val == 1 and user_logged_in():
                                launch_emoji()
                            meta_pending = False
                            meta_swallowed = True
                            continue

                        if code == evdev.ecodes.KEY_P and meta_held:
                            if val == 1 and user_logged_in():
                                launch_display_osd()
                            meta_pending = False
                            meta_swallowed = True
                            continue

                        if code == evdev.ecodes.KEY_F and meta_held:
                            if val == 1 and user_logged_in():
                                launch_krunner()
                            meta_pending = False
                            meta_swallowed = True
                            continue

                        if code == evdev.ecodes.KEY_F23:
                            if val == 1 and user_logged_in():
                                toggle_ai_terminal()
                            continue

                        if meta_pending and val == 1:
                            relay.key(evdev.ecodes.KEY_LEFTMETA, 1)
                            meta_pending = False

                    relay.forward(event)
                    continue

                if event.type != evdev.ecodes.EV_KEY:
                    continue

                if event.value != 1:
                    continue

                if event.code == evdev.ecodes.KEY_CAMERA:
                    if camera_enabled:
                        write_file(CAMERA_UNBIND, CAMERA_USB)
                        camera_enabled = False
                        cled.set_value(GPIO_CLED, Value.INACTIVE)
                    else:
                        write_file(CAMERA_BIND, CAMERA_USB)
                        camera_enabled = True
                        cled.set_value(GPIO_CLED, Value.ACTIVE)
                    save_state(camera_enabled)
                    if user_logged_in():
                        show_osd('camera-on' if camera_enabled else 'camera-off',
                                 'Camera On' if camera_enabled else 'Camera Off')

if __name__ == '__main__':
    main()
