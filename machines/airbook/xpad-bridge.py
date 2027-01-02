#!/usr/bin/env python3
"""Relay the physical Xbox pad to a virtual Xbox 360 pad (045e:028e).

Wine's udev backend doesn't recognise this pad's 20d6:2015 IDs as a gamepad.
The virtual pad gives it the standard Xbox 360 ID and keeps winebus on the
synchronous udev backend instead of SDL's backlog-prone event queue.
"""
import errno
import fcntl
import glob
import math
import os
import struct
import time

EV_SYN, EV_KEY, EV_ABS = 0x00, 0x01, 0x03
SYN_REPORT = 0
BTN_CODES = [304, 305, 307, 308, 310, 311, 314, 315, 316, 317, 318]
ABS_AXES = {
    0: (-32768, 32767, 16, 128),
    1: (-32768, 32767, 16, 128),
    2: (0, 1023, 0, 0),
    3: (-32768, 32767, 16, 128),
    4: (-32768, 32767, 16, 128),
    5: (0, 1023, 0, 0),
    16: (-1, 1, 0, 0),
    17: (-1, 1, 0, 0),
}
STICKS = ((0, 1), (3, 4))
DEADZONE = 0.2 * 32767

def iow(type_, nr, size):
    return (1 << 30) | (size << 16) | (ord(type_) << 8) | nr

UI_DEV_CREATE = 0x5501
UI_DEV_DESTROY = 0x5502
UI_SET_EVBIT = iow("U", 100, 4)
UI_SET_KEYBIT = iow("U", 101, 4)
UI_SET_ABSBIT = iow("U", 103, 4)
UI_ABS_SETUP = iow("U", 4, 28)
UI_DEV_SETUP = iow("U", 3, 92)

EVENT = struct.Struct("qqHHi")

def make_uinput():
    fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
    for ev in (EV_SYN, EV_KEY, EV_ABS):
        fcntl.ioctl(fd, UI_SET_EVBIT, ev)
    for code in BTN_CODES:
        fcntl.ioctl(fd, UI_SET_KEYBIT, code)
    for code, (mn, mx, fuzz, flat) in ABS_AXES.items():
        fcntl.ioctl(fd, UI_SET_ABSBIT, code)
        setup = struct.pack("HHiiiiii", code, 0, 0, mn, mx, fuzz, flat, 0)
        fcntl.ioctl(fd, UI_ABS_SETUP, setup)
    name = b"Microsoft X-Box 360 pad".ljust(80, b"\0")
    dev = struct.pack("HHHH", 0x03, 0x045e, 0x028e, 0x0114) + name + struct.pack("I", 0)
    assert len(dev) == 92
    fcntl.ioctl(fd, UI_DEV_SETUP, dev)
    fcntl.ioctl(fd, UI_DEV_CREATE)
    return fd

def find_pad():
    for path in glob.glob("/dev/input/by-id/*Xbox*event-joystick"):
        if os.path.exists(path):
            return os.path.realpath(path)
    return None

def emit(fd, ev_type, code, value):
    os.write(fd, EVENT.pack(0, 0, ev_type, code, value))

def map_stick(x, y):
    mag = math.hypot(x, y)
    if mag <= DEADZONE:
        return 0, 0
    scale = (mag - DEADZONE) / (32767.0 - DEADZONE) * 32767.0 / mag
    return int(x * scale), int(y * scale)

class Relay:
    def __init__(self, ufd):
        self.ufd = ufd
        self.raw = {code: 0 for code in ABS_AXES}
        self.out = {code: 0 for code in ABS_AXES}
        self.pressed = set()
        self.dirty = False

    def _set_abs(self, code, value):
        value = max(ABS_AXES[code][0], min(ABS_AXES[code][1], value))
        if self.out[code] == value:
            return
        self.out[code] = value
        emit(self.ufd, EV_ABS, code, value)
        self.dirty = True

    def axis(self, code, value):
        self.raw[code] = value
        for xc, yc in STICKS:
            if code in (xc, yc):
                x, y = map_stick(self.raw[xc], self.raw[yc])
                self._set_abs(xc, x)
                self._set_abs(yc, y)
                return
        self._set_abs(code, value)

    def key(self, code, value):
        emit(self.ufd, EV_KEY, code, value)
        if value:
            self.pressed.add(code)
        else:
            self.pressed.discard(code)
        self.dirty = True

    def flush(self):
        if self.dirty:
            emit(self.ufd, EV_SYN, SYN_REPORT, 0)
            self.dirty = False

    def reset(self):
        changed = False
        for code in ABS_AXES:
            self.raw[code] = 0
            if self.out[code] != 0:
                self.out[code] = 0
                emit(self.ufd, EV_ABS, code, 0)
                changed = True
        for code in self.pressed:
            emit(self.ufd, EV_KEY, code, 0)
            changed = True
        self.pressed.clear()
        if changed:
            emit(self.ufd, EV_SYN, SYN_REPORT, 0)
        self.dirty = False

def relay(ufd, src):
    r = Relay(ufd)
    try:
        while True:
            try:
                data = os.read(src, EVENT.size)
            except OSError as e:
                if e.errno == errno.EINTR:
                    continue
                raise
            if len(data) < EVENT.size:
                break
            _, _, ev_type, code, value = EVENT.unpack(data)
            if ev_type == EV_KEY:
                r.key(code, value)
            elif ev_type == EV_ABS:
                r.axis(code, value)
            elif ev_type == EV_SYN and code == SYN_REPORT:
                r.flush()
    finally:
        r.reset()

def main():
    ufd = make_uinput()
    try:
        while True:
            path = find_pad()
            if not path:
                time.sleep(0.5)
                continue
            try:
                src = os.open(path, os.O_RDONLY)
                try:
                    relay(ufd, src)
                finally:
                    os.close(src)
            except OSError as e:
                print(f"xpad-bridge: {path}: {e}", flush=True)
            time.sleep(0.5)
    finally:
        try:
            fcntl.ioctl(ufd, UI_DEV_DESTROY)
        except OSError:
            pass
        os.close(ufd)

if __name__ == "__main__":
    main()
