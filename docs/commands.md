# Kawori commands

The commands used most often for building, installing and testing Kawori.

## The normal loop

From the Kawori repository root:

```sh
cd ~/Projects/kawori-linux

# build the ISO
sudo ./iso/build-iso.sh

# replace the test disk
./scripts/vm/create-vm.sh --force

# boot the live ISO
./scripts/vm/run-vm.sh
```

In the live guest:

```text
login:  root
password: kawori
```

Then run the installer:

```sh
kawori-install
```

When the installer finishes:

```sh
poweroff
```

Back on the host, boot the installed disk without the ISO:

```sh
./scripts/vm/run-vm.sh --disk-only
```

That is the full loop.

## Build from a clean checkout

Only needed on a new machine or after changing host prerequisites:

```sh
./scripts/check-host.sh
./scripts/fetch-upstream.sh
./scripts/bootstrap.sh
./scripts/build-packages.sh
sudo ./iso/build-iso.sh
```

## Rebuilding packages and the repo

Normal package build, non-root:

```sh
./scripts/build-packages.sh
```

Build selected packages only:

```sh
KAWORI_PACKAGES="kawori-rice kawori-desktop-common" ./scripts/build-packages.sh
```

Verify the local repo:

```sh
./scripts/verify-repo.sh
```

Publish the signed repo to the website:

```sh
./scripts/publish-repo.sh

cd ~/Projects/etokiyra.github.io
git add site/repo
git commit -m "repo: update Kawori packages"
git push
```

The remote repo is:

```text
https://kaworilinux.org/repo
```

Check it:

```sh
curl -I https://kaworilinux.org/repo/x86_64-repodata
```

## ISO builds

```sh
# normal GUI live ISO
sudo ./iso/build-iso.sh

# serial console enabled in the live guest
KAWORI_SERIAL=1 sudo ./iso/build-iso.sh

# keep the mklive work directory
KAWORI_KEEP_BUILD=1 sudo ./iso/build-iso.sh

# explicit output path
KAWORI_OUT=$PWD/out/kawori-test.iso sudo ./iso/build-iso.sh
```

The newest ISO:

```sh
ls -lt out/*.iso | head
```

`run-vm.sh` automatically boots the newest `out/*.iso`.

## VM disk

Create or replace the default 24 GiB disk:

```sh
./scripts/vm/create-vm.sh --force
```

Bigger disk:

```sh
KAWORI_VM_SIZE=40G ./scripts/vm/create-vm.sh --force
```

Custom disk:

```sh
KAWORI_VM_DISK=$PWD/build/vm/kawori-2.qcow2 \
  ./scripts/vm/create-vm.sh
```

`--force` also removes `build/vm/OVMF_VARS.fd`, so stale UEFI boot entries do
not point at the deleted disk.

## Booting

```sh
# newest ISO, UEFI, GUI (keyboard grabs on hover)
./scripts/vm/run-vm.sh

# newest ISO, serial console attached to the terminal
./scripts/vm/run-vm.sh --serial

# BIOS instead of UEFI
./scripts/vm/run-vm.sh --bios

# installed disk only, no ISO attached
./scripts/vm/run-vm.sh --disk-only

# installed disk with serial
./scripts/vm/run-vm.sh --disk-only --serial

# explicit ISO
./scripts/vm/run-vm.sh --iso out/kawori-x86_64-20261208.iso

# custom resources
./scripts/vm/run-vm.sh --memory 8192 --cpus 6
```

Use `--disk-only` after installation. Plain `run-vm.sh` attaches the ISO and
boots it first, because the VM uses `-boot order=d`.

If you boot without `--serial`, the guest serial output is written to:

```text
build/vm/serial.log
```

Follow it with:

```sh
tail -f build/vm/serial.log
```

## Keyboard focus in the VM

The QEMU window uses `grab-on-hover=on`: move the pointer into the VM window
and it takes the keyboard. This matters for Wayland compositors because the
host window manager otherwise eats `Super` shortcuts.

Toggle the grab manually with:

```text
Ctrl+Alt+G
```

If `Super+Enter` still opens a host terminal, the QEMU window does not have the
keyboard grab. Move the pointer into the VM and try again, or press
`Ctrl+Alt+G`.

## Installer

Interactive install after logging in as root:

```sh
kawori-install
```

Shortcut with preselected disk/profile/filesystem/kernel:

```sh
kawori-install \
  --profile dwl \
  --kernel mainline \
  --fs btrfs \
  --disk /dev/vda
```

Still interactive for user, password, hostname and confirmations.

Plan only:

```sh
kawori-install --dry-run --disk /dev/vda
```

Manual partitioning:

```sh
kawori-install --layout manual --root-part /dev/vda3 --esp-part /dev/vda1
```

LUKS uses a separate unencrypted `/boot`:

```sh
kawori-install --disk /dev/vda --fs btrfs --luks
```

The installer checks the network before touching the disk and offers a Wi-Fi
helper if the live image is offline.

## First boot

At the installed system login, use the first user you created during the
installer, not `root`. If you chose `test`, it is `test`.

Check the installation:

```sh
uname -r
cat /etc/os-release
findmnt -no FSTYPE /
swapon --show
rc-status
```

## SSH

Inside the installed guest:

```sh
sudo rc-update add sshd default
sudo rc-service sshd start
rc-service sshd status
```

From the host:

```sh
ssh -p 2222 <your-user>@127.0.0.1
```

If the host key changed because the VM disk was recreated:

```sh
ssh-keygen -R '[127.0.0.1]:2222'
```

If SSH is refused, inside the guest:

```sh
rc-service sshd status
ss -tlnp | grep ':22'
```

## Updates

Refresh the package indexes:

```sh
sudo xbps-install -S
```

Update the whole system:

```sh
sudo xbps-install -Su
```

Or through `rei`:

```sh
rei update
```

Search and install:

```sh
rei search firefox
rei install firefox
```

The installed system uses both the offline snapshot and the hosted repo:

```conf
repository=/var/db/kawori/repo
repository=https://kaworilinux.org/repo
```

## Wallpaper

```sh
kawori-wallpaper dark
kawori-wallpaper light
```

The setting is stored in `~/.config/kawori/wallpaper`. Window-manager sessions
pick it up on the next login.

## Diagnostics

```sh
# services
rc-status
rc-service <name> status
rc-update show default

# kernel and boot messages
uname -a
sudo dmesg --level=err,warn

# OpenRC log
sudo tail -80 /var/log/rc.log

# disk and swap
lsblk -f
findmnt -no SOURCE,FSTYPE,OPTIONS /
swapon --show

# package database (file checks are noisy by design)
sudo xbps-pkgdb -a --checks dependencies,alternatives,pkgdb

# installed Kawori packages
xbps-query -l | grep kawori
```

Session helper logs:

```sh
cat "$XDG_RUNTIME_DIR"/kawori-*.log
```

## Live host share

The host exposes `build/vm/share` over 9p. In the guest:

```sh
sudo mkdir -p /mnt/host
sudo mount -t 9p -o trans=virtio,version=9p2000.L hostshare /mnt/host
```

## Resetting

```sh
# replace the VM disk
./scripts/vm/create-vm.sh --force

# remove build artifacts (keeps the repo)
rm -rf build out
```

## Fix greetd input conflict

If a Wayland profile has greetd and agetty sharing a VT, input is duplicated or
lost. On the installed system:

```sh
sudo sed -i 's/^vt = .*/vt = 2/' /etc/greetd/config.toml
sudo rc-update del agetty.tty2 default || true
sudo rc-service agetty.tty2 stop || true
sudo rc-service greetd restart
```

Then use `Ctrl+Alt+F2` for greetd. `Ctrl+Alt+F1` is the recovery getty.

## Fix dwl backend error

If dwl prints:

```text
Could not connect to remote display: No such file or directory
couldn't create backend
```

then `WAYLAND_DISPLAY` is set in dwl's environment, so wlroots is trying to use
the nested Wayland backend instead of DRM. Update `kawori-rice` (the fixed
wrapper unsets it for dwl) or remove the variable from `/usr/bin/kawori-dwl`.

## Common mistakes

- Running `run-vm.sh` after installation without `--disk-only` boots the ISO
  again.
- Running `build-packages.sh` as root. It builds as a normal user.
- Running `build-iso.sh` as a normal user. It needs root for mounts.
- Using `ssh -p 22` against the VM. The host forwards port `2222`.
- Expecting the live image to autologin. Log in as `root` / `kawori`.
- Expecting the installer to start automatically. Run `kawori-install`.
- Pressing `Super` shortcuts while the QEMU window is not grabbed. Use
  `Ctrl+Alt+G` or move the pointer into the VM window.
