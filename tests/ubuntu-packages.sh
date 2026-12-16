#!/bin/bash
# Exercise the build helper without touching the host's APT configuration.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export DISTRO_VERSION=24.04 BUILD_MODE=full SOURCE_REGION=auto
export TRACE="$tmp/log"

apt-get() {
    echo "apt $*" >> "$TRACE"
    case "$*" in
        *--print-uris*) echo 'After this operation, 2217 MB of additional disk space will be used.' ;;
        *--download-only*) [[ ${FAIL:-} != download || -f $TRACE.retry ]] ;;
        *--no-download*) [[ ${FAIL:-} != install ]] ;;
        *) return 1 ;;
    esac
}
df() { printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\nroot 9999999 1 %s 50%% /\n' "${FREE:-8000000}"; }
cat() {
    [[ $1 == /usr/local/share/dev-container/apt-region ]] || return 1
    echo "${CURRENT:-global}"
}
configure-sources() { echo "refresh $*" >> "$TRACE"; touch "$TRACE.retry"; }
export -f apt-get configure-sources df cat
run_group() {
    : > "$TRACE"
    rm -f "$TRACE.retry"
    bash scripts/container/ubuntu-packages.sh "$1" 2>"$tmp/err"
}

if FREE=1000000 run_group essential; then exit 1; fi
grep -q 'Insufficient container storage' "$tmp/err"
grep -q 'libstdc++-13-dev' "$TRACE"
if grep -q -- '--download-only' "$TRACE"; then exit 1; fi

run_group essential
grep -q -- '--no-download install .*openssh-server' "$TRACE"
if grep -q refresh "$TRACE"; then exit 1; fi

FAIL=download run_group tools
grep -qx 'refresh cn' "$TRACE"
[[ $(grep -c -- '--download-only' "$TRACE") == 2 ]]
CURRENT=cn SOURCE_REGION=cn FAIL=download run_group development
grep -qx 'refresh global' "$TRACE"
SOURCE_REGION=global FAIL=download run_group python
grep -qx 'refresh global' "$TRACE"
if FAIL=install run_group essential; then exit 1; fi
if grep -q refresh "$TRACE"; then exit 1; fi
BUILD_MODE=minimal run_group shell
[[ ! -s $TRACE ]]
BUILD_MODE=minimal run_group llvm
[[ ! -s $TRACE ]]
if run_group unknown; then exit 1; fi
[[ ! -s $TRACE ]]
echo 'Ubuntu package tests passed'

BUILD_MODE=slim run_group essential
grep -q -- '--no-install-recommends' "$TRACE"
if grep -Eq 'ffmpeg|imagemagick|libboost|openblas' "$TRACE"; then exit 1; fi
