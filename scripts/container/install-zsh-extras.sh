#!/bin/bash
# Optional downloads. Never load a partial clone or replace a user's checkout.
set -eu
export GIT_TERMINAL_PROMPT=0
fetch() (
    local repo=$1 dest=$2 entry=$3 stage
    if [[ -s $dest/$entry ]]; then return 0; fi
    if [[ -e $dest || -L $dest ]]; then
        echo "[WARN] Preserving existing $dest" >&2
        return 1
    fi
    stage=$(mktemp -d "$HOME/.zsh-download.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    if timeout 45 git clone --depth=1 "https://github.com/$repo.git" "$stage/repo" &&
        [[ -s $stage/repo/$entry ]] && mv -T "$stage/repo" "$dest"; then
        return 0
    fi
    echo "[WARN] Could not install $repo. Keeping the local Zsh configuration." >&2
    return 1
)

omz=$HOME/.oh-my-zsh
case ${1:-all} in
    all|omz) fetch ohmyzsh/ohmyzsh "$omz" oh-my-zsh.sh || exit 0 ;;
    plugins) [[ -s $omz/oh-my-zsh.sh ]] || { echo "Run install_omz first." >&2; exit 1; } ;;
    *) exit 1 ;;
esac
if [[ ${1:-all} != omz ]]; then
    mkdir -p "$omz/custom/plugins"
    for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
        fetch "zsh-users/$plugin" "$omz/custom/plugins/$plugin" "$plugin.plugin.zsh" || :
    done
fi
