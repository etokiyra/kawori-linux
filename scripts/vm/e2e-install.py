#!/usr/bin/env python3
"""Install a Kawori serial test ISO and smoke-test the installed system.

This is a test harness, not part of the installed system.

It boots a serial-enabled ISO (``KAWORI_SERIAL=1``, built into
``out/kawori-test-*.iso``) with a blank disk, logs in on ttyS0, downloads an
installer script from a tiny host HTTP server, waits for the guest to power
off, then boots the installed disk with a QEMU guest-agent channel and runs
``scripts/vm/smoke-test.sh --json`` inside the guest.

The live image has no guest agent, so the install phase uses the serial
console. The installed system does have one when the installer detects a
hypervisor, which is how the smoke phase is driven without SSH.
"""

import argparse
import base64
import http.server
import json
import re
import shlex
import socket
import subprocess
import sys
import threading
import time
from pathlib import Path

ANSI = re.compile(rb"\x1b\[[0-9;?]*[A-Za-z]|\x1b\][^\x07]*\x07")


def newest_iso(repo):
    candidates = sorted(
        (repo / "out").glob("kawori-test-offline-*.iso"),
        key=lambda p: p.stat().st_mtime,
    )
    if not candidates:
        raise SystemExit(
            "no out/kawori-test-offline-*.iso; run "
            "'touch build/iso-serial && sudo -n /usr/local/libexec/kawori-build-iso offline'"
        )
    return candidates[-1]


DIAG = b"""#!/bin/sh
set -x
command -v mount
readlink -f "$(command -v mount)"
mount --version 2>&1 | head -1
ls -l /bin/mount /usr/bin/mount 2>/dev/null
sgdisk --zap-all /dev/vda
sgdisk -n 1:0:+512M -t 1:ef00 -c 1:KAWORI_ESP /dev/vda
sgdisk -n 2:0:0 -t 2:8300 -c 2:KAWORI_ROOT /dev/vda
partprobe /dev/vda
udevadm settle
lsblk -f
mkfs.fat -F32 -n KAWORI_ESP /dev/vda1
blkid /dev/vda1
od -An -tx1 -N 32 /dev/vda1
mkdir -p /mnt/x
mount /dev/vda1 /mnt/x
echo mount_rc=$?
findmnt /mnt/x
mount | grep /mnt/x
umount /mnt/x
poweroff -f
"""


def manual_prep_script(layout, uefi, luks):
    """Create existing partitions in the live guest before a manual install."""
    lines = [
        "#!/bin/sh",
        "set -eu",
        "sgdisk --zap-all /dev/vda",
    ]
    if uefi:
        lines.append("sgdisk -n 1:0:+512M -t 1:ef00 -c 1:EXISTING_ESP /dev/vda")
        if luks:
            lines.append("sgdisk -n 2:0:+1G -t 2:8300 -c 2:EXISTING_BOOT /dev/vda")
            lines.append("sgdisk -n 3:0:0 -t 3:8300 -c 3:EXISTING_ROOT /dev/vda")
            root, esp, boot = "/dev/vda3", "/dev/vda1", " --boot-part /dev/vda2"
        else:
            lines.append("sgdisk -n 2:0:0 -t 2:8300 -c 2:EXISTING_ROOT /dev/vda")
            root, esp, boot = "/dev/vda2", "/dev/vda1", ""
    else:
        lines.append("sgdisk -n 1:0:+1M -t 1:ef02 -c 1:EXISTING_BIOS /dev/vda")
        if luks:
            lines.append("sgdisk -n 2:0:+1G -t 2:8300 -c 2:EXISTING_BOOT /dev/vda")
            lines.append("sgdisk -n 3:0:0 -t 3:8300 -c 3:EXISTING_ROOT /dev/vda")
            root, esp, boot = "/dev/vda3", "", " --boot-part /dev/vda2"
        else:
            lines.append("sgdisk -n 2:0:0 -t 2:8300 -c 2:EXISTING_ROOT /dev/vda")
            root, esp, boot = "/dev/vda2", "", ""
    lines += [
        "partprobe /dev/vda",
        "udevadm settle",
    ]
    if uefi:
        lines += [
            "mkfs.fat -F32 -n EXISTESP /dev/vda1",
            "mkdir -p /mnt/esp",
            "modprobe vfat 2>/dev/null || true",
            "mount -t vfat /dev/vda1 /mnt/esp",
            "printf 'manual\\n' > /mnt/esp/kawori-manual-marker",
            "sync",
            "umount /mnt/esp",
        ]
    lines.append(
        "printf '%s' '"
        + " ".join(
            [
                "--layout manual",
                f"--root-part {root}",
                f"--esp-part {esp}" if esp else "",
                boot.strip(),
            ]
        ).strip()
        + "' > /tmp/kawori-layout-opts"
    )
    return "\n".join(lines) + "\n"


def serve(
    repo,
    profile,
    trace=False,
    diag=False,
    hypr_shell=None,
    fs="ext4",
    luks=False,
    layout="full",
    uefi=True,
    offline=False,
    kernel="linux-lts",
):
    mode = "offline" if offline else "online"
    if offline:
        profile = "none"
    runner = "bash -x kawori-install" if trace else "kawori-install"
    extra = f" --hypr-shell {hypr_shell}" if hypr_shell else ""
    luks_opt = " --luks" if luks else ""
    feed = "test\\ntest\\n\\ntest\\ntest\\n" if luks else "test\\ntest\\n\\n"
    manual = ""
    layout_opts = " --layout full"
    if layout == "manual":
        prep = manual_prep_script(layout, uefi, luks)
        manual = (
            "printf '%s' '"
            + prep.replace("'", "'\\''")
            + "' > /tmp/kawori-manual-prep.sh\n"
            + "sh /tmp/kawori-manual-prep.sh || "
            + "{ echo KAWORI-INSTALL-FAIL; sync; poweroff -f; exit 1; }\n"
        )
        layout_opts = " $(cat /tmp/kawori-layout-opts)"
    patch = ""
    if luks:
        patch = r"""
  mkdir -p /mnt/bp
  if mount /dev/vda2 /mnt/bp; then
    cfg=/mnt/bp/grub/grub.cfg
    if [ -f "$cfg" ]; then
      sed -i 's/[[:space:]]quiet//g' "$cfg" || true
      sed -i '/^[[:space:]]*linux[[:space:]]/ s/$/ console=tty0 console=ttyS0,115200/' "$cfg" || true
      { printf 'insmod serial\nserial --unit=0 --speed=115200\nterminal_input console serial\nterminal_output console serial\n'; cat "$cfg"; } > /tmp/grub.patched
      mv /tmp/grub.patched "$cfg"
    fi
    sync
    umount /mnt/bp
  fi"""
    if diag:
        install = DIAG
    else:
        install = f"""#!/bin/sh
set -eu
{manual}if printf '{feed}' | {runner} \\
  --yes --{mode} --disk /dev/vda --profile {profile} --user test \\
  --hostname kawori --timezone UTC --locale en_US.UTF-8 --keymap us \\
  --fs {fs}{layout_opts} --kernel {kernel} --no-recommended{extra}{luks_opt}; then
  echo KAWORI-INSTALL-OK{patch}
else
  echo KAWORI-INSTALL-FAIL
fi
sync
poweroff -f
""".encode()
    smoke = (repo / "scripts/vm/smoke-test.sh").read_bytes()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            body = {
                "/run-install.sh": install,
                "/smoke-test.sh": smoke,
            }.get(self.path)
            if body is None:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_args):
            pass

    server = http.server.ThreadingHTTPServer(("0.0.0.0", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    server.install_script = install
    return server


class Serial:
    def __init__(self, path, log):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(2)
        self.sock.connect(str(path))
        self.buf = bytearray()
        self.log = log.open("wb")
        self._draining = False

    def close(self):
        self._draining = False
        try:
            self.log.close()
        except ValueError:
            pass
        self.sock.close()

    def start_drain(self):
        self._draining = True
        threading.Thread(target=self._drain_loop, daemon=True).start()

    def _drain_loop(self):
        while self._draining:
            try:
                chunk = self.sock.recv(4096)
            except socket.timeout:
                continue
            except OSError:
                break
            if not chunk:
                break
            self.buf += chunk
            try:
                self.log.write(chunk)
                self.log.flush()
            except ValueError:
                break

    def read_for(self, seconds):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            try:
                chunk = self.sock.recv(4096)
            except socket.timeout:
                continue
            if not chunk:
                break
            self.buf += chunk
            self.log.write(chunk)
            self.log.flush()

    def wait_for(self, needle, timeout, boot_grub=False):
        end = time.monotonic() + timeout
        pressed = False
        while time.monotonic() < end:
            plain = ANSI.sub(b"", bytes(self.buf))
            if needle in plain:
                return True
            if boot_grub and not pressed and b"GNU GRUB" in plain:
                self.sock.sendall(b"\n")
                pressed = True
            self.read_for(0.5)
        return False

    def send(self, text):
        self.sock.sendall(text.encode())
        self.read_for(0.3)

    def clear(self):
        self.buf.clear()


class QGA:
    def __init__(self, path, connect_timeout=30):
        self.path = Path(path)
        self.sock = None
        self.file = None
        self.next_id = 1
        end = time.monotonic() + connect_timeout
        while True:
            try:
                self.connect()
                break
            except OSError:
                if time.monotonic() >= end:
                    raise
                time.sleep(0.5)

    def connect(self):
        self.close()
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.settimeout(10)
        self.sock.connect(str(self.path))
        self.file = self.sock.makefile("rb")

    def close(self):
        if self.file:
            self.file.close()
            self.file = None
        if self.sock:
            self.sock.close()
            self.sock = None

    def command(self, name, **arguments):
        msg = (
            {"execute": name, "arguments": arguments}
            if arguments
            else {"execute": name}
        )
        self.sock.sendall((json.dumps(msg) + "\n").encode())
        while True:
            line = self.file.readline()
            if not line:
                raise RuntimeError("guest agent closed the connection")
            reply = json.loads(line)
            if "return" in reply or "error" in reply:
                return reply

    def wait(self, timeout=300):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            try:
                if "return" in self.command("guest-ping"):
                    return True
            except (OSError, RuntimeError, ValueError):
                # A ping sent before qemu-guest-agent opens the port is lost.
                # Reconnect so each attempt starts with a clean reader.
                try:
                    self.connect()
                except OSError:
                    pass
            time.sleep(2)
        return False

    def run(self, command, timeout=900):
        reply = self.command(
            "guest-exec",
            **{
                "path": "/bin/sh",
                "arg": ["-c", command],
                "capture-output": True,
            },
        )
        pid = reply["return"]["pid"]
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            status = self.command("guest-exec-status", pid=pid)["return"]
            if status.get("exited"):
                return (
                    status.get("exitcode", -1),
                    base64.b64decode(status.get("out-data", "")),
                    base64.b64decode(status.get("err-data", "")),
                )
            time.sleep(1)
        raise RuntimeError("guest command timed out: " + command)


def boot_qemu(
    disk,
    iso,
    serial_sock,
    qga_sock,
    qemu_log,
    boot,
    uefi,
    serial_file=None,
    graphics=False,
    network=True,
):
    args = [
        "qemu-system-x86_64",
        "-machine",
        "q35",
        "-enable-kvm",
        "-cpu",
        "host",
        "-m",
        "4096",
        "-smp",
        "4",
        "-name",
        "Kawori-e2e",
        "-rtc",
        "base=utc",
        "-drive",
        f"file={disk},if=virtio,format=qcow2",
        "-boot",
        boot,
        "-no-reboot",
        "-display",
        "none",
        "-serial",
        f"file:{serial_file}"
        if serial_file
        else f"unix:{serial_sock},server=on,wait=off",
        "-device",
        "virtio-serial-pci",
        "-chardev",
        f"socket,path={qga_sock},server=on,wait=off,id=qga0",
        "-device",
        "virtserialport,chardev=qga0,name=org.qemu.guest_agent.0",
    ]
    args += ["-nic", "user,model=virtio-net-pci" if network else "none"]
    if graphics:
        args += ["-device", "virtio-vga", "-usb", "-device", "usb-tablet"]
    else:
        args += ["-vga", "none"]
    if uefi:
        code, variables = uefi
        args += [
            "-drive",
            f"if=pflash,format=raw,readonly=on,file={code}",
            "-drive",
            f"if=pflash,format=raw,file={variables}",
        ]
    if iso:
        args += ["-cdrom", str(iso)]
    return subprocess.Popen(args, stdout=qemu_log.open("wb"), stderr=subprocess.STDOUT)


def find_ovmf():
    code_paths = [
        "/usr/share/edk2/x64/OVMF_CODE.4m.fd",
        "/usr/share/edk2/x64/OVMF_CODE.fd",
        "/usr/share/OVMF/OVMF_CODE.4m.fd",
        "/usr/share/OVMF/OVMF_CODE.fd",
        "/usr/share/edk2-ovmf/x64/OVMF_CODE.fd",
    ]
    vars_paths = [
        "/usr/share/edk2/x64/OVMF_VARS.4m.fd",
        "/usr/share/edk2/x64/OVMF_VARS.fd",
        "/usr/share/OVMF/OVMF_VARS.4m.fd",
        "/usr/share/OVMF/OVMF_VARS.fd",
        "/usr/share/edk2-ovmf/x64/OVMF_VARS.fd",
    ]
    code = next((p for p in code_paths if Path(p).is_file()), None)
    variables = next((p for p in vars_paths if Path(p).is_file()), None)
    if not code or not variables:
        raise SystemExit("OVMF firmware not found; install edk2-ovmf")
    return code, variables


def fresh_disk(disk):
    try:
        disk.unlink()
    except FileNotFoundError:
        pass
    subprocess.run(
        ["qemu-img", "create", "-f", "qcow2", str(disk), "24G"],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def launch_with_serial_progress(
    disk,
    iso,
    serial_sock,
    qga_sock,
    qemu_log,
    boot,
    uefi,
    serial_file,
    graphics,
    network,
    serial_log,
    attempts=3,
):
    """Start QEMU and retry a silent firmware early-boot hang.

    OVMF occasionally stalls before BdsDxe after printing only its terminal
    initialization. A fresh QEMU process clears it, so retry when the serial
    console shows no progress within 30 seconds.
    """
    for attempt in range(1, attempts + 1):
        for path in (serial_sock, qga_sock):
            try:
                path.unlink()
            except FileNotFoundError:
                pass
        if serial_file is not None:
            try:
                Path(serial_file).unlink()
            except FileNotFoundError:
                pass
        qemu = boot_qemu(
            disk,
            iso,
            serial_sock,
            qga_sock,
            qemu_log,
            boot,
            uefi,
            serial_file,
            graphics,
            network,
        )
        # Installed BIOS guests may not write to serial at all because GRUB and
        # the kernel use the graphical console. There is no OVMF early-boot
        # hang to detect in that case; the guest agent is the readiness check.
        if serial_file is not None and uefi is None:
            return qemu, None
        serial = None
        progressed = False
        try:
            if serial_file is None:
                end = time.monotonic() + 30
                while time.monotonic() < end and not serial_sock.exists():
                    if qemu.poll() is not None:
                        break
                    time.sleep(0.1)
                if serial_sock.exists():
                    serial = Serial(serial_sock, serial_log)
                    end = time.monotonic() + 30
                    while time.monotonic() < end:
                        serial.read_for(0.5)
                        plain = ANSI.sub(b"", bytes(serial.buf))
                        if (
                            len(serial.buf) > 200
                            or b"BdsDxe:" in plain
                            or b"GNU GRUB" in plain
                            or b"login:" in plain
                        ):
                            progressed = True
                            break
                        if qemu.poll() is not None:
                            break
            else:
                end = time.monotonic() + 30
                while time.monotonic() < end:
                    try:
                        data = Path(serial_file).read_bytes()
                    except FileNotFoundError:
                        data = b""
                    plain = ANSI.sub(b"", data)
                    if (
                        len(data) > 200
                        or b"BdsDxe:" in plain
                        or b"GNU GRUB" in plain
                        or b"login:" in plain
                    ):
                        progressed = True
                        break
                    if qemu.poll() is not None:
                        break
                    time.sleep(0.25)
        except OSError:
            progressed = False
        if progressed:
            return qemu, serial
        if serial is not None:
            serial.close()
        if qemu.poll() is None:
            qemu.terminate()
            qemu.wait(timeout=10)
        print(
            f"boot: retrying after silent firmware start ({attempt}/{attempts})",
            file=sys.stderr,
            flush=True,
        )
    return None, None


def install_phase(
    repo,
    iso,
    disk,
    serial_sock,
    qga_sock,
    log_dir,
    timeout,
    uefi,
    trace=False,
    diag=False,
    profile="xfce",
    hypr_shell=None,
    fs="ext4",
    luks=False,
    layout="full",
    offline=False,
    kernel="linux-lts",
):
    server = serve(
        repo,
        profile,
        trace,
        diag,
        hypr_shell,
        fs,
        luks,
        layout,
        uefi is not None,
        offline,
        kernel,
    )
    port = server.server_address[1]
    qemu = None
    serial = None
    try:
        qemu, serial = launch_with_serial_progress(
            disk,
            iso,
            serial_sock,
            qga_sock,
            log_dir / "e2e-install-qemu.log",
            "order=d,menu=on",
            uefi,
            None,
            uefi is None,
            not offline,
            log_dir / "e2e-install-serial.log",
        )
        if qemu is None or serial is None:
            print("install: virtual machine did not reach early boot", file=sys.stderr)
            return 1
        if not serial.wait_for(b"login:", 420, boot_grub=True):
            print("install: no serial login prompt", file=sys.stderr)
            return 1
        serial.clear()
        serial.send("root\n")
        if not serial.wait_for(b"Password:", 20):
            print("install: no password prompt", file=sys.stderr)
            return 1
        serial.clear()
        serial.send("kawori\n")
        if not serial.wait_for(b"#", 20):
            print("install: no root shell", file=sys.stderr)
            return 1
        serial.clear()
        if offline:
            payload = base64.b64encode(server.install_script).decode()
            serial.send(f"printf '%s' '{payload}' | base64 -d | sh\n")
        else:
            url = f"http://10.0.2.2:{port}/run-install.sh"
            serial.send(f"curl -fsSL {url} | sh\n")
        print("install: started", flush=True)

        end = time.monotonic() + timeout
        ok_token = b"KAWORI-INSTALL-OK"
        fail_token = b"KAWORI-INSTALL-FAIL"
        failed = False
        succeeded = False
        while time.monotonic() < end:
            serial.read_for(2)
            plain = ANSI.sub(b"", bytes(serial.buf))
            if ok_token in plain:
                print("install: finished", flush=True)
                succeeded = True
                break
            if fail_token in plain:
                print(
                    "install: failed; see build/test/e2e-install-serial.log",
                    file=sys.stderr,
                )
                failed = True
                break
            if qemu.poll() is not None:
                break
        else:
            print("install: timed out", file=sys.stderr)
            return 1
        if serial:
            serial.start_drain()
        try:
            qemu.wait(timeout=180)
        except subprocess.TimeoutExpired:
            print("install: guest did not power off after install", file=sys.stderr)
            return 1
        if diag and qemu.returncode == 0:
            succeeded = True
        if not succeeded and not failed:
            print("install: guest exited without a success marker", file=sys.stderr)
        return 0 if succeeded and not failed else 1
    finally:
        server.shutdown()
        server.server_close()
        if serial:
            serial.close()
        if qemu is not None and qemu.poll() is None:
            qemu.terminate()
            qemu.wait(timeout=10)
        for path in (serial_sock,):
            try:
                path.unlink()
            except FileNotFoundError:
                pass


LIGHTDM_PROFILES = {"xfce", "cinnamon", "mate", "lxqt", "gnome"}


def wait_for_session_bus(agent, timeout=120):
    """Wait for the graphical session's user bus to appear.

    D-Bus session launchers such as dbus-run-session may place the socket
    outside /run/user/UID/bus, so also inspect the session process's
    environment like the smoke test does.
    """
    check = (
        "if test -S /run/user/1000/bus; then exit 0; fi\n"
        "for proc in Hyprland hyprland cosmic-session cosmic-comp "
        "plasmashell kwin_wayland xfce4-session cinnamon-session cinnamon "
        "mate-session lxqt-session; do\n"
        '  pid=$(pgrep -u 1000 -x "$proc" 2>/dev/null | head -1)\n'
        '  [ -n "$pid" ] && [ -r "/proc/$pid/environ" ] || continue\n'
        "  if tr '\\0' '\\n' < \"/proc/$pid/environ\" | "
        "grep -q '^DBUS_SESSION_BUS_ADDRESS=.'; then exit 0; fi\n"
        "done\n"
        "exit 1\n"
    )
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        code, _, _ = agent.run(check)
        if code == 0:
            return True
        time.sleep(2)
    return False


def ensure_dropin(agent, conf, desired, service):
    """Write a display-manager drop-in and restart only when it changes.

    Re-running the smoke phase used to restart LightDM/SDDM while an
    autologin session was already active, killing the session the smoke test
    was about to inspect.
    """
    parent = str(Path(conf).parent)
    tmp = f"{conf}.new"
    command = (
        f"mkdir -p {shlex.quote(parent)}; "
        f"printf %s {shlex.quote(desired)} > {shlex.quote(tmp)}; "
        f"if ! cmp -s {shlex.quote(tmp)} {shlex.quote(conf)}; then "
        f"mv {shlex.quote(tmp)} {shlex.quote(conf)}; "
        f"rc-service {shlex.quote(service)} restart; "
        f"else rm -f {shlex.quote(tmp)}; fi"
    )
    return agent.run(command, timeout=180)


def enable_autologin(agent, profile):
    if profile in LIGHTDM_PROFILES:
        conf = "/etc/lightdm/lightdm.conf.d/99-kawori-test-autologin.conf"
        session = "kawori-gnome" if profile == "gnome" else profile
        agent.run(
            "getent group autologin >/dev/null || groupadd -r autologin; "
            "usermod -aG autologin test",
            timeout=180,
        )
        desired = (
            "[Seat:*]\n"
            "autologin-user=test\n"
            "autologin-user-timeout=0\n"
            f"autologin-session={session}\n"
        )
        ensure_dropin(agent, conf, desired, "lightdm")
    elif profile == "plasma":
        conf = "/etc/sddm.conf.d/99-kawori-test-autologin.conf"
        desired = "[Autologin]\nUser=test\nSession=plasma\n"
        ensure_dropin(agent, conf, desired, "sddm")
    elif profile in ("hyprland", "cosmic"):
        session = {
            "hyprland": "/usr/bin/kawori-hyprland-session",
            "cosmic": "/usr/bin/kawori-cosmic-session",
        }[profile]
        agent.run(
            "if ! grep -q '^\\[initial_session\\]' /etc/greetd/config.toml; then "
            'printf \'\\n[initial_session]\\ncommand = "%s"\\nuser = "test"\\n\' '
            f"{session} >> /etc/greetd/config.toml; "
            "rc-service greetd stop >/dev/null 2>&1 || true; "
            "sleep 2; "
            "pkill -x greetd >/dev/null 2>&1 || true; "
            "pkill -u greeter >/dev/null 2>&1 || true; "
            "sleep 1; "
            "rc-service greetd start >/dev/null 2>&1 || true; fi",
            timeout=180,
        )
    else:
        return
    if wait_for_session_bus(agent):
        return
    # On a cold boot the display manager may still be starting. Give it one
    # bounded restart only after the session failed to appear.
    if profile in LIGHTDM_PROFILES:
        service = "lightdm"
    elif profile == "plasma":
        service = "sddm"
    else:
        service = "greetd"
    # Never restart a display manager that is still running while its
    # session starts up: that kills the active session under test.
    status, _, _ = agent.run(f"rc-service {shlex.quote(service)} status")
    if status == 0:
        wait_for_session_bus(agent, timeout=30)
        return
    agent.run(f"rc-service {shlex.quote(service)} restart", timeout=180)
    wait_for_session_bus(agent)


def smoke_phase(
    repo,
    disk,
    serial_sock,
    qga_sock,
    log_dir,
    uefi,
    profile="xfce",
    autologin=False,
    luks=False,
    layout="full",
):
    for path in (serial_sock, qga_sock):
        try:
            path.unlink()
        except FileNotFoundError:
            pass
    server = serve(repo, "xfce")
    port = server.server_address[1]
    qemu = None
    serial = None
    try:
        qemu, serial = launch_with_serial_progress(
            disk,
            None,
            serial_sock,
            qga_sock,
            log_dir / "e2e-smoke-qemu.log",
            "order=c",
            uefi,
            None if luks else log_dir / "e2e-smoke-serial.log",
            True,
            True,
            log_dir / "e2e-smoke-serial.log",
        )
        if qemu is None:
            print("smoke: virtual machine did not reach early boot", file=sys.stderr)
            return 1
        if luks:
            if serial is None:
                print("smoke: no serial console for LUKS boot", file=sys.stderr)
                return 1
            end = time.monotonic() + 240
            pressed = False
            sent = False
            while time.monotonic() < end:
                serial.read_for(1)
                plain = ANSI.sub(b"", bytes(serial.buf))
                if not pressed and b"GNU GRUB" in plain:
                    serial.send("\n")
                    pressed = True
                if b"assphrase" in plain.lower():
                    serial.send("test\n")
                    sent = True
                    break
            if not sent:
                print("smoke: no LUKS passphrase prompt", file=sys.stderr)
                return 1
            print("smoke: LUKS passphrase sent", flush=True)
            # Keep draining the serial console so shutdown output is captured
            # and the chardev cannot block the guest.
            serial.start_drain()
        agent = QGA(qga_sock)
        try:
            if not agent.wait(300):
                print("smoke: guest agent did not answer", file=sys.stderr)
                return 1
            if layout == "manual" and uefi is not None:
                code, out, _ = agent.run(
                    "cat /boot/efi/kawori-manual-marker 2>/dev/null"
                )
                if code != 0 or out.strip() != b"manual":
                    print(
                        "smoke: existing ESP was not preserved (marker missing)",
                        file=sys.stderr,
                    )
                    return 1
                print("smoke: existing ESP preserved", flush=True)
            if autologin:
                enable_autologin(agent, profile)
            url = f"http://10.0.2.2:{port}/smoke-test.sh"
            require_session = "KAWORI_SMOKE_REQUIRE_SESSION=1 " if autologin else ""
            command = (
                f"curl -fsSL {url} -o /tmp/kawori-smoke.sh && "
                f"{require_session}SUDO_USER=test bash /tmp/kawori-smoke.sh --json /tmp/kawori-smoke.json; "
                "rc=$?; echo; echo BEGIN-JSON; cat /tmp/kawori-smoke.json; "
                "echo; echo END-JSON; exit $rc"
            )
            code, out, err = agent.run(command, timeout=900)
            text = out.decode(errors="replace")
            (log_dir / "e2e-smoke-output.txt").write_text(text)
            if err:
                (log_dir / "e2e-smoke-stderr.txt").write_text(
                    err.decode(errors="replace")
                )
            if "BEGIN-JSON" in text and "END-JSON" in text:
                payload = text.split("BEGIN-JSON", 1)[1].split("END-JSON", 1)[0].strip()
                try:
                    doc = json.loads(payload)
                except json.JSONDecodeError as exc:
                    print(f"smoke: bad JSON: {exc}", file=sys.stderr)
                    print(payload[:500], file=sys.stderr)
                else:
                    target = repo / "build/test/fresh-smoke.json"
                    target.write_text(json.dumps(doc, indent=2) + "\n")
                    counts = doc.get("counts", {})
                    print(
                        "smoke: %s pass=%s warn=%s fail=%s -> %s"
                        % (
                            doc.get("status"),
                            counts.get("pass"),
                            counts.get("warn"),
                            counts.get("fail"),
                            target,
                        ),
                        flush=True,
                    )
                    (log_dir / "e2e-smoke-human.txt").write_text(
                        text.split("BEGIN-JSON")[0]
                    )
            result = 0 if code == 0 else 1
            if result == 0:
                shutdown_error = None
                try:
                    reply = agent.command(
                        "guest-exec",
                        path="/bin/sh",
                        arg=["-c", "sync; nohup poweroff >/dev/null 2>&1 &"],
                    )
                    if "return" not in reply:
                        raise RuntimeError(str(reply))
                except (RuntimeError, OSError, ValueError, KeyError) as exc:
                    # The guest can close the agent channel before QGA sends a
                    # reply. QEMU's actual exit is the authoritative result.
                    shutdown_error = exc
                try:
                    qemu.wait(timeout=180)
                except subprocess.TimeoutExpired:
                    reason = (
                        str(shutdown_error)
                        if shutdown_error
                        else "guest-exec accepted; poweroff did not complete"
                    )
                    print(
                        f"smoke: guest did not power off after 180 seconds: {reason}",
                        file=sys.stderr,
                    )
                    return 1
                if qemu.returncode != 0:
                    print(
                        f"smoke: QEMU exited with status {qemu.returncode} during shutdown",
                        file=sys.stderr,
                    )
                    return 1
                if shutdown_error:
                    print("smoke: guest agent disconnected during shutdown", flush=True)
                print("smoke: guest powered off cleanly", flush=True)
            return result
        finally:
            agent.close()
    finally:
        if serial:
            serial.close()
        server.shutdown()
        server.server_close()
        if qemu is not None and qemu.poll() is None:
            qemu.terminate()
            qemu.wait(timeout=10)
        try:
            qga_sock.unlink()
        except FileNotFoundError:
            pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--iso")
    ap.add_argument("--disk", default="/tmp/opencode/kawori-e2e.qcow2")
    ap.add_argument("--profile", default="xfce")
    ap.add_argument("--fs", choices=("ext4", "xfs", "btrfs"), default="ext4")
    ap.add_argument(
        "--kernel",
        choices=("linux-lts", "linux", "linux-zen"),
        default="linux-lts",
    )
    ap.add_argument(
        "--layout",
        choices=("full", "manual"),
        default="full",
        help="manual pre-creates partitions and installs with --layout manual",
    )
    ap.add_argument("--hypr-shell", choices=("caelestia", "end4"))
    ap.add_argument(
        "--offline",
        action="store_true",
        help="install the none profile from the ISO with no guest NIC",
    )
    ap.add_argument(
        "--luks",
        action="store_true",
        help="install with a LUKS2 root and patch GRUB to ask over serial",
    )
    ap.add_argument("--install-timeout", type=int, default=3600)
    ap.add_argument(
        "--keep", action="store_true", help="keep a failed disk for inspection"
    )
    ap.add_argument(
        "--bios",
        action="store_true",
        help="boot with SeaBIOS instead of UEFI/OVMF",
    )
    ap.add_argument(
        "--autologin",
        action="store_true",
        help="log the test user in before the smoke run when supported",
    )
    ap.add_argument(
        "--diag",
        action="store_true",
        help="partition, format and mount a scratch disk instead of installing",
    )
    ap.add_argument(
        "--trace",
        action="store_true",
        help="run the installer under bash -x and keep the trace on the serial log",
    )
    ap.add_argument(
        "--smoke-only",
        action="store_true",
        help="reuse build/test/e2e-OVMF_VARS.fd and the existing disk",
    )
    ns = ap.parse_args()
    if ns.offline:
        ns.profile = "none"

    repo = Path(__file__).resolve().parents[2]
    iso = Path(ns.iso) if ns.iso else newest_iso(repo)
    disk = Path(ns.disk)
    log_dir = repo / "build/test"
    log_dir.mkdir(parents=True, exist_ok=True)
    stale = subprocess.run(
        ["pgrep", "-f", "qemu-system.*Kawori-e2e"], capture_output=True, text=True
    )
    if stale.returncode == 0:
        raise SystemExit(
            "a Kawori-e2e QEMU is still running; stop it before starting another run"
        )
    serial_sock = Path("/tmp/opencode/e2e-serial.sock")
    qga_sock = Path("/tmp/opencode/e2e-qga.sock")
    for path in (serial_sock, qga_sock):
        try:
            path.unlink()
        except FileNotFoundError:
            pass
    if ns.bios:
        uefi = None
    else:
        uefi_code, uefi_template = find_ovmf()
        # The installer writes its EFI boot entry into this file, so both
        # phases must use the same copy.
        uefi_vars = log_dir / "e2e-OVMF_VARS.fd"
        if not ns.smoke_only:
            uefi_vars.write_bytes(Path(uefi_template).read_bytes())
        uefi = (uefi_code, uefi_vars)

    print(f"iso:  {iso}", flush=True)
    print(f"disk: {disk}", flush=True)
    if ns.smoke_only:
        return smoke_phase(
            repo,
            disk,
            serial_sock,
            qga_sock,
            log_dir,
            uefi,
            ns.profile,
            ns.autologin,
            ns.luks,
            ns.layout,
        )
    fresh_disk(disk)
    try:
        rc = install_phase(
            repo,
            iso,
            disk,
            serial_sock,
            qga_sock,
            log_dir,
            ns.install_timeout,
            uefi,
            ns.trace,
            ns.diag,
            ns.profile,
            ns.hypr_shell,
            ns.fs,
            ns.luks,
            ns.layout,
            ns.offline,
            ns.kernel,
        )
        if rc != 0 or ns.diag:
            return rc
        return smoke_phase(
            repo,
            disk,
            serial_sock,
            qga_sock,
            log_dir,
            uefi,
            ns.profile,
            ns.autologin,
            ns.luks,
            ns.layout,
        )
    finally:
        if not ns.keep:
            for path in (serial_sock, qga_sock):
                try:
                    path.unlink()
                except FileNotFoundError:
                    pass


if __name__ == "__main__":
    sys.exit(main())
