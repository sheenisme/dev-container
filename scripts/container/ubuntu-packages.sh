#!/bin/bash
set -eu

# Keep the plan and the individual cached installation steps in sync.
essential=(software-properties-common gpg gnupg gnupg2 openssh-server sudo curl wget vim locales tzdata)
shell=()
if [[ $BUILD_MODE == full ]]; then shell=(zsh); fi
tools=(tldr net-tools telnet iputils-ping unzip p7zip-full ffmpeg jq poppler-utils imagemagick ripgrep tmux git gettext)
case "$DISTRO_VERSION" in
    20.04) gcc_version=9 ;;
    24.04) gcc_version=13 ;;
    *) gcc_version=12 ;;
esac
development=(gcc g++ "libstdc++-$gcc_version-dev" cmake make ninja-build automake autoconf libtool
    pkg-config libomp-dev libgmp-dev libyaml-dev libmpfr-dev)
ncurses=(libncurses5 libtinfo5)
if [[ $DISTRO_VERSION == 24.04 ]]; then ncurses=(libncurses-dev libtinfo6); fi
python=(build-essential python3 python3-pip python3-dev libpython3-dev "${ncurses[@]}" libxml2-dev
    libopenblas-dev libffi-dev libssl-dev libjpeg-dev libboost-all-dev htop rsync)

options=()
if [[ $BUILD_MODE == slim ]]; then
    options=(--no-install-recommends)
    essential=(openssh-server sudo curl vim-tiny locales tzdata)
    tools=(git)
    development=(gcc g++ cmake make)
    python=(python3)
fi

check_space() {
    # Query APT inside the build filesystem. The host workspace may be on a different disk.
    local plan required available
    plan=$(LC_ALL=C apt-get "${options[@]}" -y --print-uris install "${essential[@]}" "${shell[@]}" "${tools[@]}" "${development[@]}" "${python[@]}")
    required=$(awk '/^After this operation, [0-9.]+ MB of additional disk space/ {print int($4)}' <<< "$plan")
    available=$(df -Pk / | awk 'NR == 2 {print int($4 * 1024 / 1000000)}')
    if [[ -n $required && -n $available ]] && (( required > available )); then
        echo "Insufficient container storage: Ubuntu packages alone require about $required MB, only $available MB available." >&2
        echo "Allow extra space for downloads and full-mode tools. Check the runtime storage disk. Changing -w only moves the user home and code." >&2
        exit 1
    fi
}

install_llvm() {
    local version=$LLVM_VERSION source tool
    local global=https://apt.llvm.org cn=https://mirrors.tuna.tsinghua.edu.cn/llvm-apt
    local -a sources
    if [[ $DISTRO_VERSION == 24.04 ]]; then version=20; fi
    case "$SOURCE_REGION" in
        cn) sources=("$cn" "$global") ;;
        global) sources=("$global") ;;
        auto) sources=("$global" "$cn") ;;
        *) echo "Invalid source region: $SOURCE_REGION" >&2; exit 1 ;;
    esac
    echo "Installing LLVM $version for Ubuntu $DISTRO_VERSION ($distro_codename)"
    local list=/etc/apt/sources.list.d/llvm.list
    local -a packages=("clang-$version" "lld-$version" "lldb-$version" "llvm-$version" "clangd-$version" "libclang-$version-dev")
    if curl -fsSL --retry 1 --connect-timeout 10 --max-time 45 https://apt.llvm.org/llvm-snapshot.gpg.key -o /tmp/llvm.key &&
        gpg --batch --dearmor -o /usr/share/keyrings/llvm.gpg /tmp/llvm.key; then
        rm -f /tmp/llvm.key
        for source in "${sources[@]}"; do
            echo "deb [signed-by=/usr/share/keyrings/llvm.gpg] $source/$distro_codename/ llvm-toolchain-$distro_codename-$version main" > "$list"
            if apt-get -o APT::Update::Error-Mode=any update &&
                apt-get -y --download-only install "${packages[@]}"; then
                apt-get -y --no-download install "${packages[@]}"
                for tool in clang clang++ llvm-config lld lldb clangd; do
                    if [[ -x /usr/bin/$tool-$version ]]; then
                        update-alternatives --install "/usr/bin/$tool" "$tool" "/usr/bin/$tool-$version" 100
                    fi
                done
                return 0
            fi
        done
        rm -f "$list"
    fi
    rm -f /tmp/llvm.key
    echo "[WARN] LLVM $version download unavailable. Trying Ubuntu packages." >&2
    if apt-get -y --download-only install clang llvm; then
        apt-get -y --no-download install clang llvm
    else
        echo "[WARN] No Clang download available. Keeping GCC." >&2
    fi
}

case "${1:-}" in
    essential) check_space; packages=("${essential[@]}") ;;
    shell) packages=("${shell[@]}") ;;
    tools) packages=("${tools[@]}") ;;
    development) packages=("${development[@]}") ;;
    python) packages=("${python[@]}") ;;
    llvm)
        if [[ $BUILD_MODE == full ]]; then install_llvm; fi
        exit 0 ;;
    # Keep package indexes available for apt install in new development containers.
    clean) apt-get clean; exit 0 ;;
    *) echo "Unknown package group: ${1:-}" >&2; exit 1 ;;
esac
if (( ${#packages[@]} == 0 )); then exit 0; fi

# Retry only downloads. Never run a failing package configuration twice.
if ! apt-get "${options[@]}" -y --download-only install "${packages[@]}"; then
    current=$(cat /usr/local/share/dev-container/apt-region)
    case "$SOURCE_REGION:$current" in
        global:*) next=global ;;
        *:global) next=cn ;;
        *:cn) next=global ;;
    esac
    echo "APT download failed on $current. Refreshing $next repositories and retrying." >&2
    configure-sources "$next"
    apt-get "${options[@]}" -y --download-only install "${packages[@]}"
fi
apt-get "${options[@]}" -y --no-download install "${packages[@]}"
