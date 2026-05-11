# Building the Ryzen AI RPM

This document describes the end-to-end RPM build pipeline provided in this repository, including prerequisites, environment preparation, RPM creation, and validation on Fedora-based systems. It complements the upstream Ubuntu-focused instructions from AMD [\[1\]](#references).

## Prerequisites

- Fedora 40 or newer with kernel ≥ 6.10.
- AMD Ryzen AI-compatible hardware (e.g., Strix Point with integrated NPU).
- Access to the AMD Ryzen AI Software Early Access Lounge to download proprietary payloads.
- Internet connectivity for dependency installation.

### Required Packages

```bash
sudo dnf install python3.10  rpm-build rpmdevtools make git dpkg libarchive findutils
```

> Optional but recommended:
> ```bash
> sudo dnf install rpmlint
> ```

> **Note:** Fedora ships Python 3.11 by default. The Ryzen AI payload currently requires Python 3.10 according to AMD's documentation, so the packaging explicitly pulls in `python3.10` 

### Required Payloads

Download the following assets from the AMD Early Access Lounge and either export their paths or place the files inside the repository `downloads/` directory:

- `ryzen_ai-1.6.1.tgz` (Ryzen AI software stack)
- `xrt_202520.2.20.122_24.04-amd64-base.deb`
- `xrt_202520.2.20.122_24.04-amd64-base-dev.deb`
- `xrt_202520.2.20.122_24.04-amd64-npu.deb`
- `xrt_plugin.2.20.250102.48.release_24.04-amd64-amdxdna.deb`

## Build Pipeline Overview

The `Makefile` encodes the primary stages:

| Target | Description |
| --- | --- |
| `make config` | Verifies Fedora build dependencies are installed. |
| `make build` | Builds all RPMs (executes `prepare`, `sources`, and `rpm`). |
| `make install` | Installs locally built RPMs in the correct order via `dnf`. |
| `make check` | Confirms required RPMs are installed on the system. |
| `make prepare` | (Advanced) Populates `rpmbuild` tree and stages spec files. |
| `make sources` | (Advanced) Copies payloads into `SOURCES/`. |
| `make srpm` | (Advanced) Produces source RPMs only. |
| `make rpm` | (Advanced) Builds binary RPMs for all spec files. |
| `make lint` | Runs `rpmlint` on specs and generated RPMs. |
| `make clean` | Removes build artifacts (RPMS, BUILD, SRPMS). |
| `make distclean` | Performs `clean` and purges staged sources/specs. |

### Environment Variables

The build looks for payloads in this order:

1. Existing files under `build/rpmbuild/SOURCES/`
2. Repository `downloads/` directory (created automatically)
3. Environment variables:
   - `RYZEN_AI_TARBALL`
   - `XRT_BASE_DEB`
   - `XRT_BASE_DEV_DEB`
   - `XRT_NPU_DEB`
   - `XRT_PLUGIN_DEB`

Optional overrides:

- `RYZENAI_VERSION` (defaults to `1.6.1`)
- `XRT_VERSION` (defaults to `202520.2.20.122`)
- `XRT_PLUGIN_VERSION` (defaults to `2.20.250102.48`)

Example session:

```bash
mkdir -p downloads
cp ~/Downloads/ryzen_ai-1.6.1.tgz downloads/
cp ~/Downloads/xrt_202520.2.20.122_24.04-amd64-base.deb downloads/
cp ~/Downloads/xrt_202520.2.20.122_24.04-amd64-base-dev.deb downloads/
cp ~/Downloads/xrt_202520.2.20.122_24.04-amd64-npu.deb downloads/
cp ~/Downloads/xrt_plugin.2.20.250102.48.release_24.04-amd64-amdxdna.deb downloads/
make config
scripts/prepare_source.sh   # optional convenience helper
make build
make install
make check
```

The pipeline installs specfiles to `build/rpmbuild/SPECS/` and payloads to `build/rpmbuild/SOURCES/`. RPMs are emitted under `build/rpmbuild/RPMS/x86_64/`.

## RPM Contents

- `xrt-base` — installs the AMD Xilinx Runtime core libraries and shared assets under `/opt/xilinx/xrt` and related prefixes, running upstream maintainer scripts to mirror Debian behavior.
- `xrt-base-devel` — adds headers, pkg-config metadata, and development collateral required for building Ryzen AI applications.
- `xrt-npu` — provides AMD XDNA NPU kernel modules/firmware and executes upstream scripts (including DKMS hooks) plus `depmod` refresh.
- `xrt-plugin-amdxdna` — installs the AMD XDNA plugin integrating XRT with the NPU driver stack.
- `ryzenai` — rehosts the user-space Ryzen AI environment beneath `/opt/AMD/ryzenai`, installs `/etc/profile.d/ryzenai.sh`, and supplies the `ryzenai-quicktest` wrapper.

Inspect the corresponding specfiles in `rpm/` for implementation details.

## Validation

1. Install the generated RPMs (includes drivers, plugin, and user-space):
   ```bash
   make install
   ```
   > The install target uses `sudo` by default; override with `SUDO=<command>` if desired.
2. Source the environment and run the quick test:
   ```bash
   source /etc/profile.d/ryzenai.sh
   source /opt/AMD/ryzenai/venv/bin/activate
   ryzenai-quicktest
   ```
3. Confirm package installation state as needed:
   ```bash
   make check
   ```
4. If the quick test reports success, compile and deploy your own models per AMD's tutorials [\[1\]](#references).

### Driver Checks

After installing `xrt-npu` and `xrt-plugin-amdxdna`, validate driver availability:

```bash
xrt-smi examine
```

You should see the NPU enumerated similarly to the reference output in AMD's documentation [\[1\]](#references). Review `docs/DRIVER_PACKAGING.md` for details on how the DKMS scripts and Debian maintainer logic are integrated into the RPMs.

## Troubleshooting

- **Missing Python 3.10**: Ensure `python3.10` module is enabled (`sudo dnf module enable python39` on older systems) or install from Fedora repos.
- **Virtual environment activation fails**: Confirm the upstream tarball created the `venv` directory; if not, re-run the Ryzen AI installer manually to bootstrap the virtual environment.
- **NPU not detected**: Verify BIOS settings, kernel version (≥6.10), and driver installation.

## References

1. <a id="references"></a>AMD Ryzen AI Software 1.6.1 Documentation — Linux Installation Instructions. https://ryzenai.docs.amd.com/en/latest/linux.html

