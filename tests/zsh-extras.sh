#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp PATH="$tmp:$PATH" TERM=xterm
cp scripts/container/zshrc "$tmp/.zshrc"
cat > "$tmp/git" <<'GIT'
#!/bin/bash
set -eu
mkdir -p "$4"
case "$3" in
    *ohmyzsh*) echo 'export TEST_OMZ=yes' > "$4/oh-my-zsh.sh"; [[ ${FAIL:-} != all ]] ;;
    *autosuggestions*) echo '# installed' > "$4/zsh-autosuggestions.plugin.zsh" ;;
    *) echo 'incomplete' > "$4/zsh-syntax-highlighting.plugin.zsh"; exit 1 ;;
esac
GIT
chmod +x "$tmp/git"
helper=scripts/container/install-zsh-extras.sh
FAIL=all "$helper"
[[ ! -e $tmp/.oh-my-zsh ]]
if command -v zsh >/dev/null; then
    zsh -n "$HOME/.zshrc"
    zsh -ic 'type install_omz && type install_zsh_plugins && [[ -z $TEST_OMZ ]]'
fi
"$helper"
[[ -s $tmp/.oh-my-zsh/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.plugin.zsh ]]
[[ ! -e $tmp/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting ]]
if command -v zsh >/dev/null; then
    zsh -ic '[[ $TEST_OMZ == yes && ${plugins[*]} == zsh-autosuggestions ]]'
fi
cmp scripts/container/zshrc "$HOME/.zshrc"
echo 'Zsh offline and partial download tests passed'
