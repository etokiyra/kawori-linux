#!/bin/sh
set -u

fail=0
base_args="kawori-install --yes --online --disk /dev/vda --profile xfce --user test --hostname kawori --timezone UTC --locale en_US.UTF-8 --keymap us --fs ext4 --kernel linux-lts --no-recommended"

check_marker() {
	name="$1"
	mkdir -p /mnt/check
	if mount -r /dev/vda2 /mnt/check 2>/dev/null &&
		[ "$(cat /mnt/check/kawori-sentinel 2>/dev/null)" = keep-me ]; then
		echo "marker preserved: $name"
	else
		echo "MARKER LOST: $name"
		fail=1
	fi
	umount /mnt/check 2>/dev/null || true
}

check_failure() {
	name="$1"
	expected="$2"
	shift 2
	log="/tmp/kawori-negative-$name.log"
	status=0
	printf 'test\ntest\n\n' | "$@" >"$log" 2>&1 || status=$?
	# The installer tees through a process substitution; let its final error
	# reach the redirected file before checking the rejection reason.
	sleep 1
	if [ "$status" -eq 0 ]; then
		echo "UNEXPECTED SUCCESS: $name"
		fail=1
	elif ! grep -qi "$expected" "$log"; then
		echo "WRONG FAILURE: $name (expected: $expected)"
		tail -12 "$log"
		fail=1
	else
		echo "expected rejection: $name"
	fi
	check_marker "$name"
}

sgdisk --zap-all /dev/vda >/dev/null || exit 1
sgdisk -n 1:0:+512M -t 1:ef00 -c 1:EXISTING_ESP /dev/vda >/dev/null || exit 1
sgdisk -n 2:0:0 -t 2:8300 -c 2:EXISTING_ROOT /dev/vda >/dev/null || exit 1
partprobe /dev/vda
udevadm settle
mkfs.ext4 -F -L EXISTING_ROOT /dev/vda2 >/dev/null || exit 1
mkfs.ext4 -F -L EXISTING_ESP /dev/vda1 >/dev/null || exit 1
mkdir -p /mnt/check
mount /dev/vda2 /mnt/check || exit 1
printf 'keep-me\n' > /mnt/check/kawori-sentinel
sync
umount /mnt/check
udevadm settle

check_failure nonfat-esp 'not FAT' $base_args \
	--layout manual --root-part /dev/vda2 --esp-part /dev/vda1
check_failure aliased-duplicate 'ESP and root cannot be the same partition' $base_args \
	--layout manual --root-part /dev/vda2 --esp-part /dev/disk/by-label/EXISTING_ROOT
check_failure missing-key 'Kawori public key not found' \
	env KAWORI_KEY=/nonexistent $base_args --layout full
check_failure oversized-swap 'swapfile needs' $base_args --layout full --swap-size 24G

mkfs.fat -F32 -n EXISTESP /dev/vda1 >/dev/null || exit 1
check_failure root-target 'refusing to install over the running root' \
	env KAWORI_TARGET=/ $base_args \
	--layout manual --root-part /dev/vda2 --esp-part /dev/vda1
if ! mountpoint -q /; then
	echo 'LIVE ROOT WAS UNMOUNTED'
	fail=1
fi

mount -t tmpfs -o size=1M tmpfs /mnt || exit 1
check_failure mounted-target 'already mounted; unmount it' $base_args \
	--layout manual --root-part /dev/vda2 --esp-part /dev/vda1
if ! mountpoint -q /mnt; then
	echo 'PRE-EXISTING TARGET MOUNT WAS UNMOUNTED'
	fail=1
fi
umount /mnt || fail=1
check_marker final

if [ "$fail" -eq 0 ]; then
	echo KAWORI-NEGATIVE-PASS
else
	echo KAWORI-NEGATIVE-FAIL
fi
sync
poweroff -f
