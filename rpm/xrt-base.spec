%global deb_name xrt_%{version}_24.04-amd64-base
%global debug_package %{nil}
%global __os_install_post %{nil}

Name:           xrt-base
Version:        202610.2.21.75
Release:        1%{?dist}
Summary:        AMD Xilinx Runtime base components for Ryzen AI platforms

License:        Proprietary
URL:            https://ryzenai.docs.amd.com/en/latest/linux.html
Source0:        %{deb_name}.deb

BuildArch:      x86_64
BuildRequires:  binutils
BuildRequires:  dpkg
BuildRequires:  libarchive
BuildRequires:  findutils
Requires:       python3.10
Requires:       bash

%description
Repackages the upstream AMD Xilinx Runtime (XRT) base Debian payload for use on
Fedora-based systems. Provides the shared libraries and runtime dependencies
required by the Ryzen AI user-space stack. Reference the AMD Ryzen AI Linux
documentation for supported hardware and configuration guidance.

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
if [ -d control ]; then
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
( cd %{buildroot} && find . -mindepth 1 -printf "/%%P\n" | sort ) > %{_builddir}/%{name}-%{version}/%{name}.files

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
%doc control/control
%doc control/md5sums

%changelog
* Sun Nov 09 2025 Fedora RyzenAI Working Group <ryzenai@amd.com> - 202610.2.21.75-1
- Initial Fedora RPM conversion of AMD XRT base package.


