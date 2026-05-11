PROJECT_ROOT := $(abspath $(CURDIR))
TOPDIR := $(PROJECT_ROOT)/build/rpmbuild
SPECDIR := $(TOPDIR)/SPECS
SOURCEDIR := $(TOPDIR)/SOURCES
PAYLOAD_DIR := $(PROJECT_ROOT)/downloads
PAYLOAD_DIRS := $(SOURCEDIR) $(PAYLOAD_DIR)

SPECS := \
	ryzenai.spec \
	xrt-base.spec \
	xrt-base-devel.spec \
	xrt-npu.spec \
	xrt-plugin-amdxdna.spec

RYZENAI_VERSION ?= 1.7.1
XRT_VERSION ?= 202610.2.21.75
XRT_PLUGIN_VERSION ?= 2.21.260102.53

CONFIG_PACKAGES := python3.10 rpm-build rpmdevtools dpkg libarchive findutils make git
INSTALL_PACKAGES := xrt-base xrt-base-devel xrt-npu xrt-plugin-amdxdna ryzenai
SUDO ?= sudo

.PHONY: all help config prepare sources srpm rpm build install check lint clean distclean

all: build

help:
	@echo "Ryzen AI RPM packaging pipeline"
	@echo "Environment variables:"
	@echo "  RYZEN_AI_TARBALL=/abs/path/ryzen_ai-$(RYZENAI_VERSION).tgz"
	@echo "  XRT_BASE_DEB=/abs/path/xrt_$(XRT_VERSION)_24.04-amd64-base.deb"
	@echo "  XRT_BASE_DEV_DEB=/abs/path/xrt_$(XRT_VERSION)_24.04-amd64-base-dev.deb"
	@echo "  XRT_NPU_DEB=/abs/path/xrt_$(XRT_VERSION)_24.04-amd64-npu.deb"
	@echo "  XRT_PLUGIN_DEB=/abs/path/xrt_plugin.$(XRT_PLUGIN_VERSION).release_24.04-amd64-amdxdna.deb"
	@echo ""
	@echo "Targets:"
	@echo "  config     - Verify Fedora build dependencies are installed"
	@echo "  build      - Build all RPMs (alias for sources+rpm)"
	@echo "  install    - Install locally built RPMs via dnf"
	@echo "  check      - Verify required RPMs are installed on the system"
	@echo "  prepare    - Create rpmbuild directories and stage spec files"
	@echo "  sources    - Validate payload paths and copy artifacts into SOURCES/"
	@echo "  srpm       - Build source RPMs for all spec files"
	@echo "  rpm        - Build binary RPMs for all spec files"
	@echo "  lint       - Run rpmlint on specs and generated RPMs"
	@echo "  clean      - Remove build artifacts (BUILD, BUILDROOT, RPMS, SRPMS)"
	@echo "  distclean  - Clean plus purge staged sources and specs"

config:
	@set -eu; \
	missing=""; \
	for pkg in $(CONFIG_PACKAGES); do \
		if ! rpm -q $$pkg >/dev/null 2>&1; then \
			missing="$$missing $$pkg"; \
		fi; \
	done; \
	if [ -n "$$missing" ]; then \
		echo "Missing build dependencies:$$missing" >&2; \
		echo "Install them with:" >&2; \
		echo "  sudo dnf install$$missing" >&2; \
		exit 1; \
	fi; \
	echo "All required build dependencies are installed."

prepare:
	@mkdir -p $(TOPDIR)/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}
	@mkdir -p $(PAYLOAD_DIR)
	@for spec in $(SPECS); do \
		install -m 0644 rpm/$$spec $(SPECDIR)/$$spec; \
	done

sources: prepare
	@set -eu; \
	find_payload() { \
		dest="$$1"; \
		for dir in $(PAYLOAD_DIRS); do \
			if [ -f "$$dir/$$dest" ]; then \
				printf '%s\n' "$$dir/$$dest"; \
				return 0; \
			fi; \
		done; \
		return 1; \
	}; \
	stage() { \
		var_name="$$1"; \
		env_path="$$2"; \
		dest="$$3"; \
		if [ -f "$(SOURCEDIR)/$$dest" ]; then \
			echo "Using existing $(SOURCEDIR)/$$dest"; \
			return 0; \
		fi; \
		if path="$$(find_payload "$$dest")"; then \
			echo "Staging $$dest from $$path"; \
			install -m 0644 "$$path" "$(SOURCEDIR)/$$dest"; \
			return 0; \
		fi; \
		if [ -n "$$env_path" ]; then \
			if [ ! -f "$$env_path" ]; then \
				echo "error: $$var_name points to $$env_path but file not found" >&2; \
				exit 1; \
			fi; \
			echo "Staging $$dest from $$env_path"; \
			install -m 0644 "$$env_path" "$(SOURCEDIR)/$$dest"; \
			return 0; \
		fi; \
		echo "error: $$dest not found. Set $$var_name or place the file under $(PAYLOAD_DIR)" >&2; \
		exit 1; \
	}; \
	stage RYZEN_AI_TARBALL "${RYZEN_AI_TARBALL:-}" "ryzen_ai-$(RYZENAI_VERSION).tgz"; \
	stage XRT_BASE_DEB "${XRT_BASE_DEB:-}" "xrt_$(XRT_VERSION)_24.04-amd64-base.deb"; \
	stage XRT_BASE_DEV_DEB "${XRT_BASE_DEV_DEB:-}" "xrt_$(XRT_VERSION)_24.04-amd64-base-dev.deb"; \
	stage XRT_NPU_DEB "${XRT_NPU_DEB:-}" "xrt_$(XRT_VERSION)_24.04-amd64-npu.deb"; \
	stage XRT_PLUGIN_DEB "${XRT_PLUGIN_DEB:-}" "xrt_plugin.$(XRT_PLUGIN_VERSION).release_24.04-amd64-amdxdna.deb"

srpm: sources
	@for spec in $(SPECS); do \
		rpmbuild -bs $(SPECDIR)/$$spec --define "_topdir $(TOPDIR)"; \
	done

rpm: sources
	@for spec in $(SPECS); do \
		rpmbuild -ba $(SPECDIR)/$$spec --define "_topdir $(TOPDIR)"; \
	done

build: rpm

install:
	@set -eu; \
	for pkg in $(INSTALL_PACKAGES); do \
		rpm_path=$$(find $(TOPDIR)/RPMS -maxdepth 2 -type f -name "$${pkg}-*.rpm" -print -quit); \
		if [ -z "$$rpm_path" ]; then \
			echo "error: RPM for $$pkg not found in $(TOPDIR)/RPMS" >&2; \
			exit 1; \
		fi; \
		echo "Installing $$pkg from $$rpm_path"; \
		$(SUDO) dnf install -y "$$rpm_path"; \
	done

check:
	@set -eu; \
	missing=""; \
	for pkg in $(INSTALL_PACKAGES); do \
		if rpm -q $$pkg >/dev/null 2>&1; then \
			echo "ok: $$pkg installed"; \
		else \
			echo "missing: $$pkg"; \
			missing="$$missing $$pkg"; \
		fi; \
	done; \
	if [ -n "$$missing" ]; then \
		echo "Install missing packages with:" >&2; \
		echo "  sudo dnf install$$missing" >&2; \
		exit 1; \
	fi; \
	echo "All required Ryzen AI packages are installed."

lint:
	@if ! command -v rpmlint >/dev/null 2>&1; then \
		echo "rpmlint not found; install rpmlint to use this target"; \
		exit 1; \
	fi
	@for spec in $(SPECS); do \
		rpmlint $(SPECDIR)/$$spec; \
	done
	@if ls $(TOPDIR)/RPMS/*/*.rpm >/dev/null 2>&1; then \
		rpmlint $(TOPDIR)/RPMS/*/*.rpm; \
	fi

clean:
	rm -rf $(TOPDIR)/BUILD $(TOPDIR)/BUILDROOT $(TOPDIR)/RPMS $(TOPDIR)/SRPMS

distclean: clean
	@for spec in $(SPECS); do \
		rm -f $(SPECDIR)/$$spec; \
	done
	rm -f $(SOURCEDIR)/ryzen_ai-$(RYZENAI_VERSION).tgz
	rm -f $(SOURCEDIR)/xrt_$(XRT_VERSION)_24.04-amd64-base.deb
	rm -f $(SOURCEDIR)/xrt_$(XRT_VERSION)_24.04-amd64-base-dev.deb
	rm -f $(SOURCEDIR)/xrt_$(XRT_VERSION)_24.04-amd64-npu.deb
	rm -f $(SOURCEDIR)/xrt_plugin.$(XRT_PLUGIN_VERSION).release_24.04-amd64-amdxdna.deb

