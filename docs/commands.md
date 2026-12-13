# Commands

The commands that come up while building, testing, installing and maintaining
Kawori. Copy them carefully; several of them erase things.

## Host

```sh
# check tools, KVM, OVMF and free space
make check

# download/verify the pinned Artix base image
make fetch

# build and sign the Kawori overlay
make packages

# offline ISO only: build the no-desktop package bundle
make offline-repo

# verify package and repo signatures
make verify-repo

# list Kawori packages
make pkgs
```

## ISO and VM

```sh
# newest offline ISO, UEFI, GUI (keyboard grabs on hover)
./scripts/vm/run-vm.sh --iso

# newest online ISO
./scripts/vm/run-vm.sh --iso online

# specific ISO
./scripts/vm/run-vm.sh --iso out/kawori-offline-x86_64-YYYYMMDD.iso

# BIOS instead of UEFI
./scripts/vm/run-vm.sh --bios

# boot the installed disk instead of the ISO
./scripts/vm/run-vm.sh --disk-only

# serial console (ISO must be built with KAWORI_SERIAL=1)
# put the variable after sudo; the form before it is dropped by env_reset
sudo KAWORI_SERIAL=1 ./iso/build-iso.sh
./scripts/vm/run-vm.sh --serial

# recreate the test disk (keeps build/vm/OVMF_VARS.fd)
./scripts/vm/create-vm.sh --force

# build an ISO and keep the working tree
sudo KAWORI_KEEP_BUILD=1 ./iso/build-iso.sh

# remove build outputs; keeps build/iso, build/keys and build/vm
make clean

# remove build/ and out/ entirely
make distclean
```

The QEMU window uses `grab-on-hover=on`. If a `Super` shortcut still reaches
the host, move the pointer into the VM window or press `Ctrl+Alt+G`.

## Installer

```sh
sudo kawori-install
kawori-install --dry-run
sudo kawori-install --yes --profile xfce --disk /dev/vda
sudo kawori-install --disk /dev/vda --fs btrfs --luks
sudo kawori-install --layout manual --root-part /dev/vda3 --esp-part /dev/vda1

# offline ISO: no desktop, no network
sudo kawori-install --offline --profile none --disk /dev/vda

# offline ISO with network available: all profiles
sudo kawori-install --online --profile xfce --disk /dev/vda
```

## Installed system

```sh
# packages
sudo pacman -Syu
sudo pacman -S neovim
rei -su
rei -i neovim
rei -ai <package>

# services
sudo rc-update add sshd default
sudo rc-service NetworkManager restart
rc-status

# graphics / audio
wpctl status
pactl info
glxinfo -B

# session bus (inside a desktop session)
echo "$DBUS_SESSION_BUS_ADDRESS"
dbus-send --session --print-reply --dest=org.freedesktop.DBus \
  / org.freedesktop.DBus.ListNames >/dev/null && echo dbus-ok

# repositories
pacman -Sl extra | head
pacman -Sl multilib | head
pacman -Sl kawori | head

# logs
journalctl --no-pager -b        # if journald is installed
tail -f /var/log/rc.log         # OpenRC logger
dmesg -w
```

## SSH into the VM

The helper forwards host port 2222 to guest port 22:

```sh
ssh -p 2222 test@127.0.0.1
```

Enable sshd in the guest first:

```sh
sudo rc-update add sshd default
sudo rc-service sshd start
```

## Package repository

```sh
# build + sign into build/repo
make packages

# publish to the website tree
make publish

# then review and push the website repo
cd ~/Projects/etokiyra.github.io
git status
git add -A site/repo
git commit -m "repo: update Kawori packages"
git push
```

Import the public key on an existing system:

```sh
sudo pacman-key --add /var/db/kawori/repo/kawori.asc
sudo pacman-key --lsign-key "$(cat /usr/share/kawori/kawori-keyid)"
```

If the key id file is not present, read it from the key itself:

```sh
gpg --with-colons --import-options show-only --import \
  /var/db/kawori/repo/kawori.asc | awk -F: '/^fpr:/{print $10; exit}'
```

## Troubleshooting

| Symptom | Check |
| --- | --- |
| `Super` shortcuts open host apps | QEMU window not grabbed: `Ctrl+Alt+G`. |
| Installer says no network | `nmcli device status`, `ping -c1 kaworilinux.org`. |
| `pacman` fails in the target | `/etc/pacman.d/mirrorlist` copied, `/etc/resolv.conf` present. |
| GRUB prompt on the ISO | Volume label and `label=` must both be `KAWORI`. |
| No serial output | ISO not built with `KAWORI_SERIAL=1`. |
| AUR build fails | Package assumes systemd; try an Artix package instead. |
| Desktop has no D-Bus | The session bypassed the Kawori wrapper; check `DBUS_SESSION_BUS_ADDRESS`. |
