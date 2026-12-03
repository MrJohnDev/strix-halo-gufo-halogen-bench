# Fedora ships the openh264 binary rpm only from ciscobinary.openh264.org,
# which refuses connections from some regions. This spec rebuilds the same
# BSD-licensed library from the pinned upstream source archive; the built
# library carries SONAME libopenh264.so.8, so the auto-generated rpm
# provides satisfy libavcodec-free's dependency without that host.
%global debug_package %{nil}
# Custom %prep below does not run %setup, so tell rpm where the sources are
# for the %build and %install scriptlets.
%global buildsubdir openh264-%{version}

Name:           openh264
Version:        2.7.0
Release:        1%{?dist}
Summary:        Cisco OpenH264 H.264 codec built from the pinned upstream release
License:        BSD-2-Clause
URL:            https://github.com/cisco/openh264
Source0:        openh264-v%{version}.tar.gz
BuildRequires:  gcc-c++
BuildRequires:  make
BuildRequires:  nasm
BuildRequires:  python3

%description
Drop-in replacement for the Fedora openh264 package used by the Gufo image.

%prep
# Extract with python3's tarfile: GNU tar's openat2 use breaks under
# qemu-user emulation of foreign-architecture builds.
python3 -c "import tarfile; tarfile.open('%{_sourcedir}/openh264-v%{version}.tar.gz').extractall('.')"
cd openh264-%{version}

%build
make %{?_smp_mflags} OS=linux ARCH=x86_64

%install
# SHAREDLIB_DIR is hard-coded to $(PREFIX)/lib upstream; point it at lib64.
make install-shared DESTDIR=%{buildroot} PREFIX=%{_prefix} \
     SHAREDLIB_DIR=%{_libdir} LIBDIR_NAME=%{_lib}

%files
%license LICENSE
%{_libdir}/libopenh264.so*
%{_libdir}/pkgconfig/openh264.pc
%{_includedir}/wels
