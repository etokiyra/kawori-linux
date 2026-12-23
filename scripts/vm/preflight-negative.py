#!/usr/bin/env python3
"""Boot a serial ISO and run destructive-input rejection tests in a scratch VM."""

import http.server
import importlib.util
import sys
import threading
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("e2e", REPO / "scripts/vm/e2e-install.py")
e2e = importlib.util.module_from_spec(spec)
spec.loader.exec_module(e2e)

if len(sys.argv) != 2:
    raise SystemExit(f"usage: {sys.argv[0]} SERIAL_TEST_ISO")
iso = Path(sys.argv[1])
work = Path("/tmp/opencode/kawori-negative-vm")
work.mkdir(parents=True, exist_ok=True)
disk = work / "disk.qcow2"
serial_sock = work / "serial.sock"
qga_sock = work / "qga.sock"
for path in (serial_sock, qga_sock):
    path.unlink(missing_ok=True)
e2e.fresh_disk(disk)
code, template = e2e.find_ovmf()
variables = work / "OVMF_VARS.fd"
variables.write_bytes(Path(template).read_bytes())
guest_script = (REPO / "scripts/vm/preflight-negative.sh").read_bytes()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/negative.sh":
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(guest_script)))
        self.end_headers()
        self.wfile.write(guest_script)

    def log_message(self, *_args):
        pass


server = http.server.ThreadingHTTPServer(("0.0.0.0", 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
port = server.server_address[1]
qemu = e2e.boot_qemu(
    disk,
    iso,
    serial_sock,
    qga_sock,
    work / "qemu.log",
    "order=d,menu=on",
    (code, variables),
)
serial = None
try:
    end = time.monotonic() + 120
    while time.monotonic() < end and not serial_sock.exists():
        time.sleep(0.5)
    serial = e2e.Serial(serial_sock, work / "serial.log")
    if not serial.wait_for(b"login:", 420, boot_grub=True):
        raise SystemExit("negative: no live login prompt")
    serial.clear()
    serial.send("root\n")
    if not serial.wait_for(b"Password:", 20):
        raise SystemExit("negative: no root password prompt")
    serial.clear()
    serial.send("kawori\n")
    if not serial.wait_for(b"#", 20):
        raise SystemExit("negative: no root shell")
    serial.clear()
    serial.send(f"curl -fsSL http://10.0.2.2:{port}/negative.sh | sh\n")
    end = time.monotonic() + 600
    result = None
    while time.monotonic() < end:
        serial.read_for(2)
        plain = e2e.ANSI.sub(b"", bytes(serial.buf))
        if b"KAWORI-NEGATIVE-PASS" in plain:
            result = 0
            break
        if b"KAWORI-NEGATIVE-FAIL" in plain:
            result = 1
            break
        if qemu.poll() is not None:
            break
    if result is None:
        raise SystemExit("negative: no result token; see serial.log")
    qemu.wait(timeout=60)
    print("negative: PASS" if result == 0 else "negative: FAIL", flush=True)
    raise SystemExit(result)
finally:
    server.shutdown()
    server.server_close()
    if serial:
        serial.close()
    if qemu.poll() is None:
        qemu.terminate()
        qemu.wait(timeout=10)
