"""Test the offline signal bridge with a synthetic serial peer and no IDEmu dependency."""

from pathlib import Path
import socket
import sys
import tempfile
import threading
from types import SimpleNamespace
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from cic_signals import Signals


class Route:
    def __init__(self, tcp_port):
        if tcp_port is not None:
            raise ValueError("unexpected TCP listener")
        self.values = {}
        self.started = threading.Event()
        self.stopped = False

    def set(self, **values):
        self.values.update(values)

    def load_route(self, name, points, speed_kmh, loop):
        if not loop or points[0] != points[-1]:
            raise ValueError("expected a closed circuit")
        self.set(speed_kmh=speed_kmh, route={"progress": 0.125})

    def state(self):
        return dict(self.values)

    def on_nmea(self, emit):
        self.emit = emit

    def start(self):
        self.emit("before poll")  # Suppressed until the receiver sees a poll.
        self.started.set()

    def stop(self):
        self.stopped = True


class Receiver:
    def __init__(self, route, transmit):
        self.route = route
        self.transmit = transmit
        self.polled = self.stopped = False
        self.frames = 0

    def start(self):
        self.transmit(b"READY")

    def feed(self, chunk):
        if chunk == b"?":
            self.polled = True
            self.frames += 1
            self.transmit(b"\x00\xff")
            self.route.emit("$TEST\r\n")

    def stop(self):
        self.stopped = True


class LabSignals(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(dir="/tmp")
        self.addCleanup(folder.cleanup)
        self.work = Path(folder.name)
        self.sent = []
        self.delivered = False
        self.signals = Signals(SimpleNamespace(GpsSim=Route), SimpleNamespace(Antaris=Receiver),
                               self.work, self.send)
        self.addCleanup(self.signals.close)

    def send(self, command):
        self.sent.append(command)
        return len(command) if self.delivered else None

    def test_serial(self):
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as server:
            server.settimeout(4)
            server.bind(str(self.work / "gps.sock"))
            server.listen(1)
            self.signals.start()
            peer, _ = server.accept()
            with peer, peer.makefile("rb") as stream:
                peer.settimeout(4)
                self.assertTrue(self.signals.sim.started.wait(4))
                self.assertEqual(stream.read(5), b"READY")
                self.assertEqual(self.signals.report(b""), "@125,36,1,1,0,0,-1,0")
                peer.sendall(b"?")
                self.assertEqual(stream.read(9), b"\x00\xff$TEST\r\n")
                self.assertEqual(self.signals.report(b""), "@125,36,1,1,1,1,-1,0")
                self.signals.close()
                self.assertEqual(stream.read(1), b"")
                self.assertFalse(self.signals.worker.is_alive())
                self.assertFalse(self.signals.connected)
                self.assertTrue(self.signals.receiver.stopped and self.signals.sim.stopped)

    def test_motion_and_guest_evidence(self):
        s = self.signals
        self.assertEqual(s.report(b"new GPS fix = ?"), "@125,36,1,0,0,0,-1,0")
        s.command(22)
        self.assertEqual(s.report(b""), "@125,0,1,0,0,0,-1,0")
        s.command(24)
        log = b"ndr: new GPS fix = 3\n"
        self.assertEqual(s.report(log), "@125,0,0,0,0,0,3,0")
        s.command(23)
        self.assertEqual(s.report(log), "@125,36,0,0,0,0,3,0")
        s.command(25)
        self.assertEqual(s.report(log + b"ndr: new GPS fix = 0\n"), "@125,36,1,0,0,0,0,0")

    def test_voltage_follows_delivery(self):
        s = self.signals
        s.command(20)
        self.assertEqual(s.report(b""), "@125,36,1,0,0,0,-1,0")
        self.delivered = True
        s.command(20)
        self.assertEqual(s.report(b""), "@125,36,1,0,0,0,-1,124")
        s.command(21)
        self.delivered = False
        s.command(20)
        self.assertEqual(s.report(b""), "@125,36,1,0,0,0,-1,138")
        self.assertEqual(self.sent, ["v 124", "v 124", "v 138", "v 124"])


if __name__ == "__main__":
    unittest.main()
