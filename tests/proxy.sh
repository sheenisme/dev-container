#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" PATH="$tmp:$PATH"
mkdir "$HOME/.pip"
for file in .bashrc .zshrc .gitconfig .npmrc .condarc .pip/pip.conf; do
    echo '# Original configuration' > "$HOME/$file"
done
echo 'index-url = https://example.invalid/simple' >> "$HOME/.pip/pip.conf"
(cd "$HOME" && sha256sum .bashrc .zshrc .gitconfig .npmrc .condarc .pip/pip.conf > sums)
printf '#!/bin/bash\nexit 0\n' > "$tmp/curl"
chmod +x "$tmp/curl"
proxy=scripts/set_proxy.sh
[[ $("$proxy" --auto) == http://127.0.0.1:7890 ]]
"$proxy" --set
url='https://account:fake-secret@proxy.invalid:8080/a?token=$value&x=2'
"$proxy" -s "$url"
[[ $(stat -c %a "$HOME/.config/dev-container/proxy.sh") == 600 ]]
[[ $(grep -c 'dev-container proxy' "$HOME/.bashrc") == 1 ]]
(
    source "$HOME/.bashrc"
    [[ $http_proxy == "$url" && $https_proxy == "$url" && $PIP_PROXY == "$url" ]]
    status=$("$proxy" --status 2>&1)
    [[ $status != *fake-secret* ]]
)
if "$proxy" --set $'http://example.invalid\ninvalid' 2>/dev/null; then exit 1; fi
"$proxy" --restore
[[ ! -e $HOME/.config/dev-container/proxy.sh ]]
(cd "$HOME" && sha256sum -c sums)
echo 'Proxy tests passed'
