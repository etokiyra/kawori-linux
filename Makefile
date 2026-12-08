SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help check fetch packages verify-repo pkgs iso vm publish clean

help:
	@printf '%s\n' \
	  'Kawori Linux build targets:' \
	  '  make check       - verify host tools, KVM and the ISO toolchain' \
	  '  make fetch       - download and verify the pinned Artix base image' \
	  '  make packages    - build and sign the Kawori overlay into build/repo' \
	  '  make verify-repo - check package and repository signatures' \
	  '  make pkgs        - list Kawori overlay packages' \
	  '  make iso         - remaster a Kawori live ISO (run with sudo)' \
	  '  make vm          - boot the latest ISO in QEMU/KVM' \
	  '  make publish     - copy the signed repo into the website tree' \
	  '  make clean       - remove build outputs (keeps vendor/)'

check:
	./scripts/check-host.sh

fetch:
	./scripts/fetch-upstream.sh

packages:
	./scripts/build-packages.sh

verify-repo:
	./scripts/verify-repo.sh

pkgs:
	@for d in packages/*/; do [ -f "$$d/PKGBUILD" ] && basename "$$d"; done

iso:
	./iso/build-iso.sh

vm:
	./scripts/vm/run-vm.sh

publish:
	./scripts/publish-repo.sh

clean:
	rm -rf build/repo build/iso-work out
