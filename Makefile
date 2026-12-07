SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help check fetch bootstrap packages verify-repo pkgs iso vm clean

help:
	@printf '%s\n' \
	  'Kawori Linux build targets:' \
	  '  make check      - verify host tools, KVM and user namespaces' \
	  '  make fetch      - clone/pin upstream sources and xbps-static' \
	  '  make bootstrap  - bootstrap the xbps-src masterdir' \
	  '  make packages   - build the Kawori overlay into build/repo' \
	  '  make verify-repo - check package signatures, key and repo index' \
	  '  make pkgs       - list Kawori overlay packages' \
	  '  make iso        - build a live ISO (run with sudo)' \
	  '  make vm         - boot the latest ISO in QEMU/KVM' \
	  '  make clean      - remove build outputs (keeps vendor/)'

check:
	./scripts/check-host.sh

fetch:
	./scripts/fetch-upstream.sh

bootstrap:
	./scripts/bootstrap.sh

packages:
	./scripts/build-packages.sh

verify-repo:
	./scripts/verify-repo.sh

pkgs:
	./scripts/kawori-src.sh list

iso:
	./iso/build-iso.sh

vm:
	./scripts/vm/run-vm.sh

clean:
	rm -rf build out
