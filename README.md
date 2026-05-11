# ryzenai-rpm

Fedora-compatible RPM packaging for AMD's **Ryzen AI 1.7.1** Linux
software stack — the user-space tools, XRT runtime, and AMD XDNA NPU
plugin that let you run ONNX models on a Strix Point / Strix Halo NPU
through ORT's VitisAI execution provider.

AMD ships these as `.tgz` + `.deb` for Ubuntu 24.04. This repo
repackages them as native Fedora RPMs without modifying any AMD binary,
and adds the few system-config bits a Fedora host actually needs
(DKMS module install, memlock limits, profile.d activation).

> **Forked from / based on** the AMD Ryzen AI Linux installer (proprietary).
> Wrapper code in this repo is MIT-licensed (see [LICENSE](LICENSE));
> the AMD payloads themselves stay under AMD's EULA and are **not**
> redistributed here.

## What you get after install

| RPM | Purpose | Installed under |
|---|---|---|
| `xrt-base` | Xilinx Runtime user-space libs | `/opt/xilinx/xrt/` |
| `xrt-base-devel` | XRT headers / pkg-config | `/usr/include/xrt/` |
| `xrt-npu` | XRT NPU userspace + firmware | `/usr/lib/firmware/amdnpu/` |
| `xrt-plugin-amdxdna` | XDNA plugin + **AMD's OOT amdxdna DKMS module** + `/etc/security/limits.d/99-ryzenai-npu.conf` | `/opt/xilinx/xrt/share/amdxdna/`, `/etc/security/limits.d/` |
| `ryzenai` | Ryzen AI 1.7.1 user wheels + `install_ryzen_ai.sh` | `/opt/AMD/ryzenai/` |

After `make install`, run `xrt-smi examine` — you should see your NPU
listed (e.g. `NPU Strix @ 0000:66:00.1`, firmware `1.1.2.64`).

## Tested hardware

- **AMD Ryzen AI 9 HX 370** (Strix Point, XDNA 2 NPU @ 50 TOPS INT8)
- **Fedora 43**, kernel `6.19.12-200.fc43.x86_64`
- AMD-supplied 1.7.1 release dated **2026-03-09**

It should work on every Strix/Strix-Halo SKU and any reasonably
current Fedora kernel; the version numbers below pin the exact
upstream payload we tested against.

## Prerequisites

1. **An NPU-capable Ryzen AI CPU** (`lspci -nn | grep 17F0` must show one).
2. **Fedora kernel ≥ 6.10** (we test 6.19.x). The in-kernel `amdxdna`
   driver is fine to have loaded; the RPM ships AMD's out-of-tree
   variant via DKMS, which replaces the in-kernel one with the ABI
   that XRT 2.21 expects.
3. **AMD Ryzen AI Software Early Access Lounge** access — you have to
   download the proprietary payloads yourself, the upstream EULA does
   not permit redistribution.

## Quick start

```bash
# 0. Fedora build deps
sudo dnf install python3.10 python3.12 rpm-build rpmdevtools dpkg \
                 bsdtar libarchive findutils make git dkms \
                 kernel-devel-matched

# 1. Grab the five payloads from AMD's Early Access Lounge:
#      ryzen_ai-1.7.1.tgz
#      xrt_202610.2.21.75_24.04-amd64-base.deb
#      xrt_202610.2.21.75_24.04-amd64-base-dev.deb
#      xrt_202610.2.21.75_24.04-amd64-npu.deb
#      xrt_plugin.2.21.260102.53.release_24.04-amd64-amdxdna.deb
#    Drop them in ./downloads/

# 2. Check the toolchain is complete
make config

# 3. Build all 5 RPMs (≈45 min — the ryzenai RPM is 10 GB compressed,
#    most of that time is zstd on the cpio payload).
make build

# 4. Install
sudo make install
sudo make check

# 5. Materialise AMD's Python venv from the bundled wheels
sudo /opt/AMD/ryzenai/install_ryzen_ai.sh -a yes -p /opt/AMD/ryzenai/venv
#    (this fetches a few extra wheels from PyPI; see docs/BUILDING.md
#     for the setuptools workaround if uv chokes on websockets==10.4)

# 6. Verify
source /opt/xilinx/xrt/setup.sh
xrt-smi examine          # NPU Strix should appear
xrt-smi list             # device listing

# 7. Activate the venv when you want to use AMD's compiler stack
source /opt/AMD/ryzenai/venv/bin/activate
python -c "import onnxruntime as ort; print(ort.get_available_providers())"
# → ['VitisAIExecutionProvider', 'CPUExecutionProvider']
```

You **must** re-login (or open a fresh TTY) after the install before
running any NPU workload as a non-root user — VitisAI pins a 64 MiB
`MAP_LOCKED` region and Fedora's default `memlock=8192` is too small.
The plugin RPM ships `/etc/security/limits.d/99-ryzenai-npu.conf`
with `* hard memlock unlimited` to fix this, but PAM only re-reads
the limits on a new login session.

## Targeting a different upstream version

The Makefile is parameterised:

```bash
make build \
  RYZENAI_VERSION=1.6.1 \
  XRT_VERSION=202520.2.20.122 \
  XRT_PLUGIN_VERSION=2.20.250102.48
```

Match the version triple to what AMD publishes alongside the tarball
you downloaded — see `https://ryzenai.docs.amd.com/en/latest/linux.html`.

The repo's history records every patch that was needed for 1.7.1
(spec layouts, `%P` macro escaping, `%license` removal, debugsource
disable, system-dir filtering, DKMS replacement, memlock config —
expect to repeat a similar audit for the next release).

## Repository layout

```
.
├── Makefile                 # orchestrates prepare / sources / rpm / install / check / clean
├── rpm/
│   ├── ryzenai.spec         # Ryzen AI wheels + install_ryzen_ai.sh
│   ├── xrt-base.spec        # XRT runtime libs
│   ├── xrt-base-devel.spec  # XRT headers
│   ├── xrt-npu.spec         # NPU userspace + firmware
│   └── xrt-plugin-amdxdna.spec  # VitisAI plugin + DKMS module + limits.d
├── scripts/
│   └── prepare_source.sh    # symlinks/stages payloads into rpmbuild SOURCES/
├── docs/
│   ├── BUILDING.md          # detailed build walkthrough
│   └── DRIVER_PACKAGING.md  # DKMS / firmware / module-load notes
├── downloads/               # YOU populate this with the AMD payloads (gitignored)
└── build/                   # local rpmbuild tree (gitignored)
```

## Troubleshooting

| Symptom | Fix |
|---|---|
| `xrt-smi examine` → `mmap(...) failed (err=-11): Resource temporarily unavailable` | Re-login after install. PAM only re-reads memlock limits on a new session. |
| `Failed to load library libonnxruntime_vitisai_ep.so: libxcompiler-core-without-symbol.so not found` | The XRT plugin's deps live in `/opt/AMD/ryzenai/venv/lib/python3.12/site-packages/voe/lib/` — your loader must see it. Either source the venv's `bin/activate` or set `LD_LIBRARY_PATH` yourself. |
| `Check failed: ok in dpu_controller.cpp:47` | NPU acquisition failed. Usually another process holds `/dev/accel/accel0`; `sudo fuser /dev/accel/accel0` finds it. |
| `dkms status` shows `xrt-amdxdna/* installed (Original modules exist)` | Normal — DKMS keeps the in-kernel `amdxdna.ko.xz` archived for fallback. |
| RPM install conflict on `/usr/lib` | The spec filters filesystem-package-owned dirs from each `.deb`'s extracted file list; this should not recur, but a fresh upstream tarball with new path conventions could trip it. See `rpm/xrt-plugin-amdxdna.spec` for the filter regex. |

## Compatibility / what works

- ✅ XRT 2.21.75 user-space (`xrt-smi`, `xrt-runner`, `xclbinutil`)
- ✅ AMD XDNA DKMS module (replaces in-kernel `amdxdna` 0.6.0 with 1.0.0)
- ✅ VitisAI EP via ORT 1.23.3 (CPython 3.12 from the venv)
- ✅ Quark BF16 / INT8 ONNX quantization
- ✅ FlexML / VOE compiler chain for on-NPU model partitioning
- ⚠️  Vision: not tested (RyzenAI-SW has CNN samples that should work)
- ⚠️  ONNXRuntime-GenAI / LLMs: not tested in this repo

## License

This packaging layer is MIT-licensed. The AMD-proprietary content that
flows through it is governed by AMD's End User License Agreement —
see [`LICENSE`](LICENSE) for the precise scope split.

## References

1. AMD Ryzen AI Software 1.7.1 — Linux Installation Instructions:
   <https://ryzenai.docs.amd.com/en/latest/linux.html>
2. AMD Early Access Lounge: <https://account.amd.com/>
3. AMD XDNA Linux driver source: bundled inside the XRT plugin
   `.deb` as `/opt/xilinx/xrt/share/amdxdna/amdxdna.tar.gz`.
