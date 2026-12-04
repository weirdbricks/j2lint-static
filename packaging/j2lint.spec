# Repackages the prebuilt static j2lint binary. Nothing is compiled here.
# rpmbuild -bb --define "_sourcedir DIR" --define "j2lint_version 1.3.0" j2lint.spec
# DIR must contain: j2lint (the static binary) and LICENSE.j2lint
%global debug_package %{nil}
%global __strip /bin/true
%global __os_install_post %{nil}

Name:           j2lint
Version:        %{j2lint_version}
Release:        1
Summary:        Jinja2 linter (static single-file build)
License:        MIT
URL:            https://github.com/aristanetworks/j2lint
Source0:        j2lint
Source1:        LICENSE.j2lint
AutoReqProv:    no

%description
j2lint, the Jinja2 linter from Arista Networks, built as a single fully static
binary (Nuitka onefile, musl). It has no Python or library dependencies.

%prep

%build

%install
install -D -m 0755 %{SOURCE0} %{buildroot}%{_bindir}/j2lint
install -D -m 0644 %{SOURCE1} %{buildroot}%{_licensedir}/j2lint/LICENSE

%files
%license %{_licensedir}/j2lint/LICENSE
%{_bindir}/j2lint
