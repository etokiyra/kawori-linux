SHELL := /bin/bash
.DEFAULT_GOAL := help

KAWORI_VM_HOST ?= 127.0.0.1
KAWORI_VM_SSH_PORT ?= 2222
KAWORI_VM_USER ?= test
KAWORI_TEST_JSON ?= build/test/smoke.json

# A build/iso-serial marker builds a serial-console test image into
# out/kawori-test-*.iso instead of replacing the release-named image.
KAWORI_ISO_SERIAL ?= $(if $(wildcard build/iso-serial),1,0)
KAWORI_ISO_TEST_OUT ?= $(if $(filter 1,$(KAWORI_ISO_SERIAL)),out/kawori-test-offline-x86_64-$(shell date -u +%Y%m%d).iso,)
KAWORI_ONLINE_TEST_OUT ?= $(if $(filter 1,$(KAWORI_ISO_SERIAL)),out/kawori-test-online-x86_64-$(shell date -u +%Y%m%d).iso,)

KAWORI_TEST_PROFILE ?= xfce
KAWORI_TEST_HYPR_SHELL ?=
KAWORI_TEST_DISK ?= /tmp/opencode/kawori-e2e.qcow2
KAWORI_TEST_ISO ?=
KAWORI_TEST_BIOS ?=
KAWORI_TEST_AUTOLOGIN ?=
KAWORI_TEST_FS ?= ext4
KAWORI_TEST_KERNEL ?= linux-lts
KAWORI_TEST_LAYOUT ?= full
KAWORI_TEST_LUKS ?=
KAWORI_TEST_OFFLINE ?=

.PHONY: help check fetch packages offline-repo verify-repo pkgs iso iso-online iso-offline vm test test-lint test-fresh publish clean distclean

help:
	@printf '%s\n' \
	  'Kawori Linux build targets:' \
	  '  make check       - verify host tools, KVM and the ISO toolchain' \
	  '  make fetch       - download and verify the pinned Artix base image' \
	  '  make packages    - build and sign the Kawori overlay (stages build/repo.new)' \
	  '  make offline-repo - build the self-contained no-desktop package bundle' \
	  '  make verify-repo - check package and repository signatures' \
	  '  make pkgs        - list Kawori overlay packages' \
	  '  make iso         - build the offline (main) ISO (run with sudo)' \
	  '  make iso-online  - build the network-only ISO (run with sudo)' \
	  '  make iso-offline - build the offline (main) ISO (run with sudo)' \
	  '  make vm          - boot the latest ISO in QEMU/KVM' \
	  '  make test        - run the smoke test in the running VM over SSH' \
	  '  make test-lint   - shell syntax, voice, and ShellCheck/shfmt/namcap when present' \
	  '  make test-fresh  - install the serial test ISO on a blank disk and smoke-test it' \
	  '  make publish     - copy the signed repo into the website tree' \
	  '  make clean       - remove build outputs (keeps build/iso, build/keys, build/vm)' \
	  '  make distclean   - remove build/ and out/ entirely' \
	  '' \
	  'ISO prerequisite order (do not run the build steps as root):' \
	  '  make check && make fetch && make packages && make offline-repo' \
	  '  then: sudo make iso        (sudo make iso-online skips offline-repo)'

check:
	./scripts/check-host.sh

fetch:
	./scripts/fetch-upstream.sh

packages:
	./scripts/build-packages.sh

offline-repo:
	./scripts/build-offline-repo.sh

verify-repo:
	./scripts/verify-repo.sh

pkgs:
	@for d in packages/*/; do [ -f "$$d/PKGBUILD" ] && basename "$$d"; done

iso: iso-offline

iso-online:
	KAWORI_SERIAL=$(KAWORI_ISO_SERIAL) KAWORI_OUT=$(KAWORI_ONLINE_TEST_OUT) \
		KAWORI_ISO_VARIANT=online ./iso/build-iso.sh

iso-offline:
	KAWORI_SERIAL=$(KAWORI_ISO_SERIAL) KAWORI_OUT=$(KAWORI_ISO_TEST_OUT) \
		KAWORI_ISO_VARIANT=offline ./iso/build-iso.sh

vm:
	./scripts/vm/run-vm.sh

test-lint:
	./scripts/test-lint.sh

test:
	@mkdir -p "$(dir $(KAWORI_TEST_JSON))"
	scp -P $(KAWORI_VM_SSH_PORT) scripts/vm/smoke-test.sh \
		$(KAWORI_VM_USER)@$(KAWORI_VM_HOST):/tmp/kawori-smoke-test.sh
	@status=0; \
	ssh -t -p $(KAWORI_VM_SSH_PORT) $(KAWORI_VM_USER)@$(KAWORI_VM_HOST) \
		'sudo -v; bash /tmp/kawori-smoke-test.sh --json /tmp/kawori-smoke.json' \
		|| status=$$?; \
	scp -P $(KAWORI_VM_SSH_PORT) \
		$(KAWORI_VM_USER)@$(KAWORI_VM_HOST):/tmp/kawori-smoke.json \
		$(KAWORI_TEST_JSON) || exit $$status; \
	exit $$status

test-fresh:
	@args="--profile $(KAWORI_TEST_PROFILE) --fs $(KAWORI_TEST_FS) --layout $(KAWORI_TEST_LAYOUT) --disk $(KAWORI_TEST_DISK)"; \
	if [ -n "$(KAWORI_TEST_KERNEL)" ]; then args="$$args --kernel $(KAWORI_TEST_KERNEL)"; fi; \
	if [ -n "$(KAWORI_TEST_ISO)" ]; then args="$$args --iso $(KAWORI_TEST_ISO)"; fi; \
	if [ -n "$(KAWORI_TEST_LUKS)" ]; then args="$$args --luks"; fi; \
	if [ -n "$(KAWORI_TEST_OFFLINE)" ]; then args="$$args --offline"; fi; \
	if [ -n "$(KAWORI_TEST_HYPR_SHELL)" ]; then \
		args="$$args --hypr-shell $(KAWORI_TEST_HYPR_SHELL)"; \
	fi; \
	if [ -n "$(KAWORI_TEST_BIOS)" ]; then args="$$args --bios"; fi; \
	if [ -n "$(KAWORI_TEST_AUTOLOGIN)" ]; then args="$$args --autologin"; fi; \
	exec ./scripts/vm/e2e-install.py $$args

publish:
	./scripts/publish-repo.sh

# Keeps build/iso (base image), build/keys (signing key) and build/vm (disks).
clean:
	rm -rf build/repo build/repo.new build/offline build/offline-work build/iso-work out

distclean:
	rm -rf build out
