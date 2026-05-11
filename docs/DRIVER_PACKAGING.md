# Packaging AMD XRT and NPU Drivers

AMD distributes the Xilinx Runtime (XRT) stack and AMD XDNA NPU drivers as Ubuntu-focused Debian packages [\[1\]](#references). This repository converts those payloads into Fedora-compatible RPMs via the spec files in `rpm/xrt-*.spec`. The following notes summarize the approach so contributors can maintain and extend the packaging.

## Source Ingestion

- Each spec declares the upstream `.deb` file as `Source0`.
- `%prep` unpacks the Debian archive (`ar x`) and extracts `data.tar.*` and `control.tar.*` with `bsdtar`, isolating payload files (`data/`) and maintainer scripts (`control/`).
- `%install` copies `data/` directly into `%{buildroot}`, mirroring the vendor filesystem layout (e.g., `/opt/xilinx/xrt`, `/lib/firmware`, `/usr/lib/dkms`).
- Maintainer scripts are staged under `%{_libexec}/<package>/` for reuse during scriptlets.
- File lists are generated dynamically using `find` to guarantee all content is captured without manually enumerating paths.

## Maintainer Scripts and DKMS Integration

- `%pre`, `%post`, `%preun`, and `%postun` invoke the extracted maintainer scripts when present, passing the same arguments Debian would (e.g., `configure`, `remove`). This preserves DKMS registration and other setup steps shipped by AMD.
- `xrt-npu` additionally calls `depmod -a` after installation and removal to ensure kernel module dependency caches are refreshed.
- Runtime dependencies (`Requires`) include `dkms`, `systemd`, and other prerequisites surfaced by the upstream scripts.

## Package Relationships

- `xrt-base` delivers shared libraries and runtime support.
- `xrt-base-devel` depends on `xrt-base` and adds headers and development tools.
- `xrt-npu` depends on `xrt-base`, supplies kernel modules/firmware, and runs DKMS hooks.
- `xrt-plugin-amdxdna` depends on both `xrt-base` and `xrt-npu`, installing the plugin glue required by Ryzen AI workloads.
- The top-level `ryzenai` package requires these driver/runtime RPMs to guarantee a functional stack.

## Updating to New Vendor Releases

1. Update version macros at the top of each spec and in the repository `Makefile`/scripts.
2. Adjust `Source0` filenames to match the new payload naming convention.
3. Rebuild: `make distclean && export … && make rpm`.
4. Run the validation checklist below to confirm DKMS and runtime components still operate.

## Validation Checklist

- Verify `xrt-smi examine` enumerates the NPU.
- Confirm `/opt/xilinx/xrt/setup.sh` sources successfully (provided by `xrt-base`).
- Reboot or reload DKMS modules if requested by the maintainer scripts.
- Run `ryzenai-quicktest` to ensure the end-to-end stack is functional.

## References

1. <a id="references"></a>AMD Ryzen AI Software 1.6.1 Documentation — Linux Installation Instructions. https://ryzenai.docs.amd.com/en/latest/linux.html

