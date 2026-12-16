#!/bin/bash
# Record package operations without connecting to a repository or invoking yum.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export TRACE="$tmp/log" DISTRO_VERSION=7 BUILD_MODE=full

yum() {
    echo "$*" >> "$TRACE"
    if [[ $1 == list ]]; then
        [[ $3 != "${UNAVAILABLE:-}" ]]
    else
        [[ $* != "${FAIL:-}" ]]
    fi
}
export -f yum
run_group() {
    : > "$TRACE"
    bash scripts/container/centos-packages.sh "$1" > "$tmp/out" 2>&1
}

for DISTRO_VERSION in 7 8; do
    if [[ $DISTRO_VERSION == 7 ]]; then
        locales=glibc-common
        cmake=cmake3
    else
        locales='glibc-langpack-en glibc-langpack-zh'
        cmake=cmake
    fi
    run_group essential
    [[ $(head -1 "$TRACE") == 'install -y epel-release' ]]
    grep -Fxq "install -y openssh-server sudo curl wget vim tzdata $locales" "$TRACE"
    run_group tools
    grep -Fxq 'install -y net-tools telnet iputils unzip p7zip jq tmux git' "$TRACE"
    UNAVAILABLE=ninja-build run_group development
    grep -Fxq 'groupinstall -y Development Tools' "$TRACE"
    grep -Fq "install -y gcc gcc-c++ $cmake " "$TRACE"
    grep -Fxq 'list available ninja-build' "$TRACE"
    if grep -Fxq 'install -y ninja-build' "$TRACE"; then exit 1; fi
    grep -Fxq 'install -y libyaml-devel' "$TRACE"
    run_group python
    grep -Fq 'install -y python3 python3-pip python3-devel' "$TRACE"
    grep -Fxq 'install -y openblas-devel' "$TRACE"
    for group in shell llvm; do
        BUILD_MODE=minimal run_group "$group"
        [[ ! -s $TRACE ]]
    done
    run_group shell
    grep -Fxq 'install -y zsh' "$TRACE"
    run_group llvm
    grep -Fxq 'install -y clang llvm llvm-devel clang-devel' "$TRACE"
    run_group clean
    grep -Fxq 'clean all' "$TRACE"
done

if FAIL='groupinstall -y Development Tools' run_group development; then exit 1; fi
[[ $(wc -l < "$TRACE") == 1 ]]
if FAIL='install -y ninja-build' run_group development; then exit 1; fi
if FAIL='install -y epel-release' run_group essential; then exit 1; fi
if DISTRO_VERSION=9 run_group essential; then exit 1; fi
[[ ! -s $TRACE ]]
if run_group unknown; then exit 1; fi
[[ ! -s $TRACE ]]
echo 'CentOS package tests passed'

BUILD_MODE=slim run_group development
grep -Fxq 'install -y gcc gcc-c++ cmake make' "$TRACE"
[[ $(wc -l < "$TRACE") == 1 ]]
