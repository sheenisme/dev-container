#!/bin/bash
set -eu

case "$DISTRO_VERSION" in
    7) locales=(glibc-common); cmake=cmake3 ;;
    8) locales=(glibc-langpack-en glibc-langpack-zh); cmake=cmake ;;
    *) echo "Unsupported CentOS version: $DISTRO_VERSION" >&2; exit 1 ;;
esac

# These packages are absent from some CentOS vaults and EPEL architectures.
install_optional() {
    local package
    for package in "$@"; do
        if yum list available "$package" >/dev/null 2>&1; then
            yum install -y "$package"
        else
            echo "Skipping optional package: $package (not listed as available)"
        fi
    done
}

if [[ $BUILD_MODE == slim ]]; then
    case "${1:-}" in
        tools) yum install -y git; exit ;;
        development) yum install -y gcc gcc-c++ "$cmake" make; exit ;;
        python) yum install -y python3; exit ;;
    esac
fi

case "${1:-}" in
    essential)
        yum install -y epel-release
        yum install -y openssh-server sudo curl wget vim tzdata "${locales[@]}"
        ;;
    shell)
        if [[ $BUILD_MODE == full ]]; then yum install -y zsh; fi
        ;;
    tools)
        yum install -y net-tools telnet iputils unzip p7zip jq tmux git
        ;;
    development)
        yum groupinstall -y "Development Tools"
        yum install -y gcc gcc-c++ "$cmake" make automake autoconf libtool pkgconfig gmp-devel mpfr-devel
        install_optional ninja-build libyaml-devel
        ;;
    python)
        yum install -y python3 python3-pip python3-devel ncurses-devel libxml2-devel \
            libffi-devel openssl-devel libjpeg-devel boost-devel htop rsync
        install_optional openblas-devel
        ;;
    llvm)
        if [[ $BUILD_MODE == full ]]; then yum install -y clang llvm llvm-devel clang-devel; fi
        ;;
    clean) yum clean all ;;
    *) echo "Unknown package group: ${1:-}" >&2; exit 1 ;;
esac
