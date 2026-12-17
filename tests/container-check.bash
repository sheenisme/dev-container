#!/bin/bash
# Executed as sheen inside each CI image via bash -s.
set -euo pipefail
mode=$1
test "$(id -un)" = sheen
test "$(stat -c %a "$HOME/.ssh/authorized_keys")" = 600
id -nG | grep -Eq '(^| )(wheel|sudo)( |$)'
command -v sudo
getent hosts "$(hostname)"
if command -v apt-cache >/dev/null; then
    apt-cache show zsh >/dev/null
    apt-get -s install zsh >/dev/null
fi
git --version
python3 -c 'import sys; assert sys.version_info.major == 3'
gcc --version
g++ --version
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
printf '%s\n' '#include <stdio.h>' 'int main(void) { puts("hello"); return 0; }' > hello.c
printf '%s\n' 'cmake_minimum_required(VERSION 3.5)' 'project(check C)' 'add_executable(hello hello.c)' > CMakeLists.txt
cmake_bin=$(command -v cmake3 || command -v cmake)
CC=gcc "$cmake_bin" .
"$cmake_bin" --build .
test "$(./hello)" = hello
if [[ $mode == full ]]; then
    clang --version
    clang hello.c -o with-clang
    test "$(./with-clang)" = hello
    "$HOME/miniconda3/bin/conda" --version
    "$HOME/miniconda3/bin/python" -c 'import ssl, sys; print(sys.version)'
    test -s "$HOME/.zshrc"
    zsh -n "$HOME/.zshrc"
    grep -Fxq '# Custom terminal settings' "$HOME/.zshrc"
    grep -Fxq '# Installation helper functions' "$HOME/.zshrc"
    grep -Fxq 'bindkey -e' "$HOME/.zshrc_basic"
    TERM=xterm zsh -ic 'type install_omz && type install_zsh_plugins'
    # Exercise the same login file with neither plugins nor Conda available.
    mkdir "$tmp/offline"
    cp /usr/local/share/dev-container/zshrc "$tmp/offline/.zshrc"
    HOME="$tmp/offline" TERM=xterm timeout 15 zsh -lic 'type install_omz && type install_zsh_plugins && test -n "$PS1"'
else
    test ! -e "$HOME/miniconda3"
    if command -v zsh || command -v clang; then exit 1; fi
fi
