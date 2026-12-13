#!/usr/bin/env python3
"""Analyze the default playback device for Jiva's music view."""

from array import array
from cmath import exp
import json
from math import cos, log10, pi
import os
import re
import select
import signal
import subprocess
import sys
from threading import Event, Thread
from time import monotonic


RATE = 24_000
WINDOW = 2048
HOP = WINDOW // 2
FRAME_BYTES = 4
BAND_COUNT = 18
WINDOW_COEFFICIENTS = [0.5 - 0.5 * cos(2 * pi * i / (WINDOW - 1)) for i in range(WINDOW)]
FFT_GAIN = 2 / (32768 * sum(WINDOW_COEFFICIENTS))
BIN_EDGES = [round(40 * (10_000 / 40) ** (i / BAND_COUNT) * WINDOW / RATE)
             for i in range(BAND_COUNT + 1)]
for index in range(1, len(BIN_EDGES)):
    BIN_EDGES[index] = max(BIN_EDGES[index], BIN_EDGES[index - 1] + 1)

BIT_REVERSED = [int(f'{index:0{(WINDOW - 1).bit_length()}b}'[::-1], 2) for index in range(WINDOW)]
FFT_ROOTS = [exp(-2j * pi * index / WINDOW) for index in range(WINDOW // 2)]
SERVICE = 'org.jiva.Audio1'
CAPTURE_LEASE = 1.8


def spectrum(raw):
    pcm = array('h', raw)
    if sys.byteorder == 'big':
        pcm.byteswap()
    samples = [complex(pcm[2 * i], pcm[2 * i + 1]) * WINDOW_COEFFICIENTS[i]
               for i in BIT_REVERSED]

    width = 2
    while width <= WINDOW:
        half = width // 2
        step = WINDOW // width
        for start in range(0, WINDOW, width):
            for offset in range(half):
                lower = start + offset
                upper = lower + half
                even = samples[lower]
                odd = samples[upper] * FFT_ROOTS[offset * step]
                samples[lower], samples[upper] = even + odd, even - odd
        width *= 2

    # A complex FFT holds left and right together. Sum their power without downmixing.
    result = []
    for low, high in zip(BIN_EDGES, BIN_EDGES[1:]):
        peak = max((abs(samples[i]) ** 2 + abs(samples[-i]) ** 2) * 0.5
                   for i in range(low, high))
        db = 10 * log10(max(1e-12, peak * FFT_GAIN * FFT_GAIN))
        result.append(round(max(0, min(1, (db + 61) / 58)), 3))
    return result


def playback_target():
    try:
        info = subprocess.run(['wpctl', 'inspect', '@DEFAULT_AUDIO_SINK@'],
                              capture_output=True, text=True, check=True, timeout=0.9).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    if not re.search(r'^\s*\*?\s*media\.class\s*=\s*"Audio/Sink"\s*$', info, re.MULTILINE):
        return None
    serial = re.search(r'^\s*\*?\s*object\.serial\s*=\s*"(\d+)"\s*$', info, re.MULTILINE)
    return serial[1] if serial else None


def monitor(target):
    properties = {
        'application.name': 'Jiva Visualizer',
        'node.name': 'jiva-playback-visualizer',
        'stream.capture.sink': True,
        'node.dont-fallback': True,
        'node.dont-reconnect': True,
        'node.dont-move': True,
        'node.passive': True,
    }
    return subprocess.Popen(
        ['pw-cat', '--record', '--raw', '--rate', str(RATE), '--channels', '2',
         '--format', 's16', '--latency', '42ms', '--target', target,
         '--properties', json.dumps(properties), '-'],
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    )


class AudioMonitor:
    def __init__(self):
        self.requested = monotonic() - CAPTURE_LEASE
        self.latest = (0, '')
        self.wake = Event()
        self.closed = Event()
        self.worker = Thread(target=self.run, name='playback-monitor')
        self.worker.start()

    def read(self):
        self.requested = monotonic()
        self.wake.set()
        timestamp, levels = self.latest
        return levels if self.requested - timestamp < 0.7 else ''

    def close(self):
        self.closed.set()
        self.wake.set()
        self.worker.join()

    def run(self):
        while not self.closed.is_set():
            if monotonic() - self.requested >= CAPTURE_LEASE:
                self.wake.clear()
                self.wake.wait(0.3)
                continue
            target = playback_target()
            if target is None:
                self.closed.wait(1.5)
                continue
            try:
                process = monitor(target)
            except OSError:
                self.closed.wait(2)
                continue
            try:
                self.capture(process, target)
            finally:
                if process.poll() is None:
                    process.terminate()
                    try:
                        process.wait(0.4)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.wait()
                process.stdout.close()
                self.latest = (0, '')
            self.closed.wait(0.3)

    def capture(self, process, target):
        stream = process.stdout.fileno()
        buffer = bytearray()
        check_route = monotonic() + 2.5
        while not self.closed.is_set() and monotonic() - self.requested < CAPTURE_LEASE:
            if monotonic() >= check_route:
                if playback_target() != target:
                    return
                check_route = monotonic() + 2.5
            if not select.select([stream], [], [], 0.25)[0]:
                continue
            chunk = os.read(stream, 16_384)
            if not chunk:
                return
            buffer.extend(chunk)
            while len(buffer) >= WINDOW * FRAME_BYTES:
                levels = spectrum(buffer[:WINDOW * FRAME_BYTES])
                self.latest = (monotonic(), json.dumps(levels, separators=(',', ':')))
                del buffer[:HOP * FRAME_BYTES]


def serve():
    import gi
    gi.require_version('Gio', '2.0')
    from gi.repository import Gio, GLib

    interface = Gio.DBusNodeInfo.new_for_xml(f'''
        <node><interface name="{SERVICE}">
            <method name="ReadSpectrum"><arg name="bands" type="s" direction="out"/></method>
        </interface></node>
    ''').interfaces[0]
    audio = AudioMonitor()
    loop = GLib.MainLoop()

    def read_spectrum(conn, sender, path, iface, method, parameters, invocation):
        invocation.return_value(GLib.Variant('(s)', (audio.read(),)))

    def register(conn, name):
        conn.register_object('/Spectrum', interface, read_spectrum, None, None)

    def idle_check():
        if monotonic() - audio.requested < 15:
            return GLib.SOURCE_CONTINUE
        loop.quit()
        return GLib.SOURCE_REMOVE

    owner = Gio.bus_own_name(Gio.BusType.SESSION, SERVICE, Gio.BusNameOwnerFlags.NONE,
                             register, None, lambda *_: loop.quit())
    GLib.timeout_add_seconds(2, idle_check)
    GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
    try:
        loop.run()
    finally:
        audio.close()
        Gio.bus_unown_name(owner)


if __name__ == '__main__':
    serve()
