#!/bin/bash
set -eu
# Fixed installers and SHA-256 values from https://repo.anaconda.com/miniconda/
arch=$(uname -m)
case "${distro:-${DISTRO_NAME:-}${DISTRO_VERSION:-}}:$arch" in
    centos7:x86_64) release=24.11.1-0; checksum=636b209b00b6673471f846581829d4b96b9c3378679925a59a584257c3fef5a3 ;;
    centos7:aarch64) release=24.11.1-0; checksum=9180a2f1fab799fd76e9ef914643269dcf5bad9d455623b905b87f5d39ae140f ;;
    *:x86_64) release=25.11.1-1; checksum=498ddb7c091002e4fd76e3496d91d2d915b183d1d850bef6e060fd45e2523213 ;;
    *:aarch64) release=25.11.1-1; checksum=f51aa82c395a2c5854c28ef8b7a24e252d5daca4a7a054ec8d9d6847d1d84518 ;;
    *) echo "No verified Miniconda installer for $arch" >&2; exit 1 ;;
esac
file="Miniconda3-py312_$release-Linux-$arch.sh"
global=https://repo.anaconda.com/miniconda
cn=https://mirrors.tuna.tsinghua.edu.cn/anaconda/miniconda
case "${SOURCE_REGION:-auto}" in
    global) sources=("$global") ;;
    cn) sources=("$cn" "$global") ;;
    auto) sources=("$global" "$cn") ;;
    *) exit 1 ;;
esac
# The Miniconda installer checks its own .sh suffix before unpacking.
tmp=$(mktemp --suffix=.sh)
trap 'rm -f "$tmp"' EXIT
for source in "${sources[@]}"; do
    if curl -fsSL --retry 1 --connect-timeout 10 --max-time 180 "$source/$file" -o "$tmp" &&
        printf '%s  %s\n' "$checksum" "$tmp" | sha256sum -c -; then
        bash "$tmp" -b -p "$HOME/miniconda3"
        "$HOME/miniconda3/bin/conda" --version
        "$HOME/miniconda3/bin/conda" init zsh
        exit 0
    fi
done
echo "[WARN] No verified download for $file. Keeping system Python. Retry with install-conda." >&2
exit 75
