%global deb_name xrt_plugin.%{version}.release_24.04-amd64-amdxdna
%global debug_package %{nil}
%global __os_install_post %{nil}

Name:           xrt-plugin-amdxdna
Version:        2.21.260102.53
Release:        1%{?dist}
Summary:        AMD XRT plugin enabling AMD XDNA NPU acceleration

License:        Proprietary
URL:            https://ryzenai.docs.amd.com/en/latest/linux.html
Source0:        %{deb_name}.deb

BuildArch:      x86_64
BuildRequires:  binutils
BuildRequires:  dpkg
BuildRequires:  libarchive
BuildRequires:  findutils
Requires:       xrt-base >= 202610.2.21.75
Requires:       xrt-npu = 202610.2.21.75-1%{?dist}

%description
Installs the AMD XDNA plugin required for the Ryzen AI Neural Processing Unit
runtime. This package repackages the upstream Debian binary while preserving
its maintainer scripts for execution on Fedora-based systems.

%prep
%setup -q -T -c %{name}-%{version}
cp %{SOURCE0} .
ar x %{SOURCE0}
mkdir control data
for archive in control.tar.*; do
    bsdtar -xf "$archive" -C control
done
for archive in data.tar.*; do
    bsdtar -xf "$archive" -C data
done

%build
# No build step required

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}
cp -a data/. %{buildroot}/

# XRT 2.21 mmap()s a 64 MiB MAP_LOCKED region on /dev/accel/accel0 for the
# NPU's DRM heap. The default RLIMIT_MEMLOCK of 8 MiB makes that fail with
# EAGAIN, so xrt-smi (and any user-space NPU client) cannot init the device.
# Raise the limit for all login sessions.
install -D -m 0644 /dev/stdin %{buildroot}%{_sysconfdir}/security/limits.d/99-ryzenai-npu.conf <<'EOF'
# Installed by xrt-plugin-amdxdna. AMD XRT 2.21 pins a 64 MiB DRM heap with
# MAP_LOCKED when opening the NPU; the default 8 MiB memlock cap kills it.
* soft memlock unlimited
* hard memlock unlimited
EOF
if [ -d control ]; then
    if [ -f control/preinst ]; then
        install -D -m 0755 control/preinst %{buildroot}%{_libexec}/%{name}/preinst
    fi
    if [ -f control/postinst ]; then
        install -D -m 0755 control/postinst %{buildroot}%{_libexec}/%{name}/postinst
    fi
    if [ -f control/prerm ]; then
        install -D -m 0755 control/prerm %{buildroot}%{_libexec}/%{name}/prerm
    fi
    if [ -f control/postrm ]; then
        install -D -m 0755 control/postrm %{buildroot}%{_libexec}/%{name}/postrm
    fi
fi
( cd %{buildroot} && find . -mindepth 1 -printf "/%%P\n" | grep -vE '^/(usr|usr/lib|usr/lib64|usr/bin|usr/sbin|usr/share|usr/include|usr/local|usr/lib/firmware|etc|etc/OpenCL|etc/OpenCL/vendors|etc/security|etc/security/limits\.d|opt|var|var/lib|var/cache|var/log|lib|lib64|bin|sbin|home|root|tmp|run)$' | sort ) > %{_builddir}/%{name}-%{version}/%{name}.files

%pre
if [ -x %{_libexec}/%{name}/preinst ]; then
    %{_libexec}/%{name}/preinst install ||:
fi

%post
if [ -x %{_libexec}/%{name}/postinst ]; then
    %{_libexec}/%{name}/postinst configure ||:
fi

%preun
if [ "$1" -eq 0 ] && [ -x %{_libexec}/%{name}/prerm ]; then
    %{_libexec}/%{name}/prerm remove ||:
fi

%postun
if [ "$1" -eq 0 ] && [ -x %{_libexec}/%{name}/postrm ]; then
    %{_libexec}/%{name}/postrm remove ||:
fi

%files -f %{_builddir}/%{name}-%{version}/%{name}.files
%config(noreplace) %{_sysconfdir}/security/limits.d/99-ryzenai-npu.conf
%doc control/control
%doc control/md5sums

%changelog
* Sun Nov 09 2025 Fedora RyzenAI Working Group <ryzenai@amd.com> - 2.21.260102.53-1
- Initial Fedora RPM conversion of AMD XDNA plugin package.


