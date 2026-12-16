#!/bin/bash
set -eu
mode=$1
action=${2:-components}
missing=0
report() {
    local name=$1
    shift
    if "$@" >/dev/null 2>&1; then
        echo "$name: installed"
    else
        echo "$name: unavailable"
        missing=1
    fi
}
if [[ $action == repair-tools ]]; then
    [[ $mode == full ]] || { echo "Repair requires Full" >&2; exit 1; }
    install-zsh-extras
    if [[ ! -e $HOME/miniconda3 ]]; then install-conda || echo "Conda installation failed" >&2; fi
fi
echo "Component report ($mode) as $(id -un) (UID $EUID)"
if [[ ${DEV_CANN:-} == 1 || ${DEV_ASCEND:-} == 1 ]]; then
    report "CANN headers" test -r "${ASCEND_TOOLKIT_HOME:-/usr/local/Ascend/ascend-toolkit/latest}/include/acl/acl.h"
    report "CANN runtime" test -r "${ASCEND_TOOLKIT_HOME:-/usr/local/Ascend/ascend-toolkit/latest}/lib64/libascendcl.so"
fi
if [[ ${DEV_ASCEND:-} == 1 ]]; then
    if ! command -v npu-smi >/dev/null; then
        echo "Ascend: npu-smi unavailable. Check the host driver installation."
    elif result=$(timeout 15 npu-smi info 2>&1); then
        echo "Ascend: npu-smi info succeeded"
    elif [[ $result == *-8020* ]]; then
        echo "Ascend: npu-smi failed for $(id -un) (-8020). Check user access and host device allocation."
    else
        echo "Ascend: npu-smi info failed. Check device permissions and driver compatibility."
    fi
fi
report GCC command -v gcc
report CMake bash -c 'command -v cmake3 || command -v cmake'
report Python python3 --version
if [[ $mode == full ]]; then
    report Zsh command -v zsh
    report Clang command -v clang
    if [[ ${distro:-} == ubuntu* ]]; then
        version=18
        if [[ $distro == ubuntu24.04 ]]; then version=20; fi
        report "LLVM $version (otherwise distribution fallback or GCC)" command -v "clang-$version"
    fi
    report Miniconda "$HOME/miniconda3/bin/conda" --version
    report Oh-My-Zsh test -s "$HOME/.oh-my-zsh/oh-my-zsh.sh"
    for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
        report "$plugin" test -s "$HOME/.oh-my-zsh/custom/plugins/$plugin/$plugin.plugin.zsh"
    done
    if ((missing)); then
        echo "Retry missing home tools with --repair-tools. Rebuild for missing system tools."
        [[ $action == components ]] || exit 1
    fi
fi
