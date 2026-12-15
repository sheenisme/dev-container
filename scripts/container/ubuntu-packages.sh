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

check_space() {
    # Query APT inside the build filesystem. The host workspace may be on a different disk.
    local plan required available
    plan=$(LC_ALL=C apt-get -y --print-uris install "${essential[@]}" "${shell[@]}" "${tools[@]}" "${development[@]}" "${python[@]}")
    required=$(awk '/^After this operation, [0-9.]+ MB of additional disk space/ {print int($4)}' <<< "$plan")
    available=$(df -Pk / | awk 'NR == 2 {print int($4 * 1024 / 1000000)}')
    if [[ -n $required && -n $available ]] && (( required > available )); then
        echo "Insufficient container storage: Ubuntu packages alone require about $required MB, only $available MB available." >&2
        echo "Allow extra space for downloads and full-mode tools. Check the runtime storage disk. Changing -w only moves the user home and code." >&2
        exit 1
    fi
}

case "$1" in
    essential) check_space; packages=("${essential[@]}") ;;
    shell) packages=("${shell[@]}") ;;
    tools) packages=("${tools[@]}") ;;
    development) packages=("${development[@]}") ;;
    python) packages=("${python[@]}") ;;
    *) echo "Unknown package group: $1" >&2; exit 1 ;;
esac
if (( ${#packages[@]} == 0 )); then exit 0; fi

# Retry only downloads. Never run a failing package configuration twice.
if ! apt-get -y --download-only install "${packages[@]}"; then
    current=$(cat /usr/local/share/dev-container/apt-region)
    case "$SOURCE_REGION:$current" in
        global:*) next=global ;;
        *:global) next=cn ;;
        *:cn) next=global ;;
    esac
    echo "APT download failed on $current. Refreshing $next repositories and retrying." >&2
    configure-sources "$next"
    apt-get -y --download-only install "${packages[@]}"
fi
apt-get -y --no-download install "${packages[@]}"
