#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp TRACE=$tmp/log DISTRO_NAME=centos DISTRO_VERSION=7 SOURCE_REGION=auto
uname() { echo "${ARCH:-x86_64}"; }
curl() {
    [[ ${!#} == *.sh ]] || return 1
    echo "$*" >> "$TRACE"
    [[ ${OFFLINE:-0} == 0 ]] || return 7
    printf '#!/bin/bash\nmkdir -p "$HOME/miniconda3/bin"\nprintf "#!/bin/bash\\nexit 0\\n" > "$HOME/miniconda3/bin/conda"\nchmod +x "$HOME/miniconda3/bin/conda"\n' > "${!#}"
}
sha256sum() { read -r hash path; echo "$hash" >> "$TRACE"; [[ ${BAD_HASH:-0} == 0 && ${#hash} == 64 ]]; }
export -f uname curl sha256sum
if BAD_HASH=1 scripts/container/install-conda.sh 2>/dev/null; then exit 1; else [[ $? == 75 ]]; fi
if OFFLINE=1 scripts/container/install-conda.sh 2>/dev/null; then exit 1; else [[ $? == 75 ]]; fi
[[ ! -d $tmp/miniconda3 ]]
grep -q 'py312_24.11.1-0-Linux-x86_64.sh' "$TRACE"
grep -q 'tuna.tsinghua' "$TRACE"
scripts/container/install-conda.sh
DISTRO_VERSION=8 ARCH=aarch64 scripts/container/install-conda.sh
grep -q 'py312_25.11.1-1-Linux-aarch64.sh' "$TRACE"
echo 'Conda tests passed'
