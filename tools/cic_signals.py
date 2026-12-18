"""Synthetic GPS and power for this Mac's isolated CIC lab. No vehicle interfaces."""
import socket
import threading

# Fictional rectangular circuit. No user or device location is read.
ROUTE = [(48.000, 11.000), (48.000, 11.006), (48.003, 11.006),
         (48.003, 11.000), (48.000, 11.000)]


class Signals:
    def __init__(self, gps, antaris, work, send):
        self.sim = gps.GpsSim(tcp_port=None)
        self.sim.set(alt=500, fix=True, sats=9)
        self.sim.load_route("Test", points=ROUTE, speed_kmh=36, loop=True)
        self.send = send
        self.path = str(work / "gps.sock")
        self.stop_event = threading.Event()
        self.connected = False
        self.voltage = 0
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(0.35)
        self.tx_lock = threading.Lock()
        self.receiver = antaris.Antaris(self.sim, self.transmit)
        self.sim.on_nmea(lambda line: self.receiver.polled and self.transmit(line))
        self.worker = threading.Thread(target=self.read_serial, daemon=True)

    def start(self):
        self.worker.start()

    def transmit(self, data):
        if not self.connected:
            return
        with self.tx_lock:
            try:
                self.sock.sendall(data if isinstance(data, bytes) else data.encode("ascii"))
            except OSError:
                self.connected = False

    def read_serial(self):
        try:
            for _ in range(100):
                try:
                    self.sock.connect(self.path)
                    break
                except (FileNotFoundError, ConnectionRefusedError):
                    if self.stop_event.wait(.1):
                        return
            else:
                return
            self.connected = True
            self.receiver.start()
            self.sim.start()
            while self.connected and not self.stop_event.is_set():
                try:
                    chunk = self.sock.recv(4096)
                except socket.timeout:
                    continue
                if not chunk:
                    break
                self.receiver.feed(chunk)
        except OSError:
            pass
        finally:
            self.connected = False

    def command(self, code):
        if code in (20, 21):
            volts = 124 if code == 20 else 138
            if self.send("v " + str(volts)):
                self.voltage = volts
        elif code in (22, 23):
            self.sim.set(speed_kmh=0 if code == 22 else 36)
        elif code in (24, 25):
            self.sim.set(fix=code == 25)

    def report(self, log):
        state = self.sim.state()
        progress = (state.get("route") or {}).get("progress", 0)
        # Driver messages are separate evidence from the synthetic source.
        result = -1
        for line in log.splitlines():
            if b"new GPS fix =" in line:
                value = line.split(b"new GPS fix =", 1)[1].strip()[:1]
                if value.isdigit():
                    result = int(value)
        values = (round(progress * 1000), round(state["speed_kmh"]), int(state["fix"]),
                  int(self.connected), int(self.receiver.polled), self.receiver.frames,
                  result, self.voltage)
        return "@" + ",".join(map(str, values))

    def close(self):
        self.stop_event.set()
        self.sock.close()
        if self.worker.is_alive():
            self.worker.join(timeout=1)
        self.receiver.stop()
        self.sim.stop()
