%global debug_package %{nil}
%global __os_install_post %{nil}

Name:           ryzenai
Version:        1.7.1
Release:        1%{?dist}
Summary:        AMD Ryzen AI software stack for Linux with NPU tooling

License:        Proprietary
URL:            https://ryzenai.docs.amd.com/en/latest/linux.html
Source0:        ryzen_ai-%{version}.tgz

BuildArch:      x86_64
Requires:       python3.10
Requires:       coreutils
Requires:       bash
Requires:       xrt-base >= 202610.2.21.75
Requires:       xrt-npu >= 202610.2.21.75
Requires:       xrt-plugin-amdxdna >= 2.21.260102.53
Recommends:     xrt-base-devel >= 202610.2.21.75

%description
The Ryzen AI software package targets AMD Neural Processing Unit (NPU) capable
platforms and provides tooling for model compilation, deployment, and testing
on Linux systems. This RPM re-packages the upstream Ryzen AI 1.7.1 release for
Fedora-based distributions, installing the software tree beneath /opt/AMD and
providing a profile fragment to simplify environment activation. Refer to the
upstream documentation for usage guidance.

%prep
%setup -q -c -n ryzen_ai-%{version}

%install
rm -rf %{buildroot}

install -d %{buildroot}/opt/AMD/ryzenai
cp -a * %{buildroot}/opt/AMD/ryzenai/

install -d %{buildroot}%{_sysconfdir}/profile.d
cat > %{buildroot}%{_sysconfdir}/profile.d/ryzenai.sh <<'EOF'
# Ryzen AI environment setup
export RYZEN_AI_INSTALLATION_PATH=/opt/AMD/ryzenai
if [ -f /opt/xilinx/xrt/setup.sh ]; then
    . /opt/xilinx/xrt/setup.sh
fi
if [ -d "${RYZEN_AI_INSTALLATION_PATH}/venv/bin" ]; then
    export PATH="${RYZEN_AI_INSTALLATION_PATH}/venv/bin:${PATH}"
fi
EOF

install -d %{buildroot}%{_bindir}
cat > %{buildroot}%{_bindir}/ryzenai-quicktest <<'EOF'
#!/usr/bin/bash
set -euo pipefail
export RYZEN_AI_INSTALLATION_PATH=/opt/AMD/ryzenai
if [ -f /opt/xilinx/xrt/setup.sh ]; then
    . /opt/xilinx/xrt/setup.sh
fi
if [ -d "${RYZEN_AI_INSTALLATION_PATH}/venv" ]; then
    # shellcheck disable=SC1091
    . "${RYZEN_AI_INSTALLATION_PATH}/venv/bin/activate"
fi
python "${RYZEN_AI_INSTALLATION_PATH}/venv/quicktest/quicktest.py" "$@"
EOF
chmod 0755 %{buildroot}%{_bindir}/ryzenai-quicktest

%files
%config(noreplace) %{_sysconfdir}/profile.d/ryzenai.sh
/opt/AMD/ryzenai
%{_bindir}/ryzenai-quicktest

%post
cat <<'EOM'
Ryzen AI 1.7.1 has been installed under /opt/AMD/ryzenai.
Before running examples, activate the environment:
  source /etc/profile.d/ryzenai.sh
  source /opt/AMD/ryzenai/venv/bin/activate
Refer to https://ryzenai.docs.amd.com/en/latest/linux.html for documentation.
EOM

%changelog
* Sun Nov 09 2025 Fedora RyzenAI Working Group <ryzenai@amd.com> - 1.7.1-1
- Initial Fedora packaging of Ryzen AI 1.7.1 release.

