#!/bin/bash
# Manage only our own environment fragment. Never rewrite pip, git, npm or conda files.
set -euo pipefail
umask 077
dir="$HOME/.config/dev-container"
config="$dir/proxy.sh"
hook='[ ! -f "$HOME/.config/dev-container/proxy.sh" ] || . "$HOME/.config/dev-container/proxy.sh" # dev-container proxy'
info() { printf '%s\n' "$*" >&2; }
fail() { info "$*"; exit 1; }
test_url() {
    curl --silent --fail --proxy "$1" --noproxy '' --connect-timeout 5 --max-time 12 \
        --output /dev/null https://github.com/
}
detect() {
    local port url
    info "Detecting a local proxy..."
    for port in 7890 8080 3128 1080 8888; do
        url="http://127.0.0.1:$port"
        if test_url "$url"; then printf '%s\n' "$url"; return 0; fi
    done
    return 1
}
set_proxy() {
    local url=$1 rc tmp
    [[ $url =~ ^(https?|socks5h?)://[^[:space:][:cntrl:]]+$ ]] || fail "Expected a single HTTP(S) or SOCKS5 proxy URL"
    mkdir -p "$dir"
    [[ ! -L $dir && -O $dir && ! -L $config ]] || fail "Unsafe proxy config path"
    if [[ -e $config ]] && ! grep -Fxq '# Managed by dev-container' "$config"; then fail "Unmanaged proxy file. Refusing to overwrite."; fi
    tmp=$(mktemp "$dir/.proxy.XXXXXXXX")
    {
        echo '# Managed by dev-container'
        printf 'export HTTP_PROXY=%q\n' "$url"
        echo 'export HTTPS_PROXY="$HTTP_PROXY" http_proxy="$HTTP_PROXY" https_proxy="$HTTP_PROXY"'
        echo 'export PIP_PROXY="$HTTP_PROXY" npm_config_proxy="$HTTP_PROXY" npm_config_https_proxy="$HTTP_PROXY"'
        echo 'export NO_PROXY="${NO_PROXY:-${no_proxy:-localhost,127.0.0.1,::1}}"'
        echo 'export no_proxy="$NO_PROXY"'
    } > "$tmp"
    mv -T "$tmp" "$config"
    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        if [[ -f $rc ]] && ! grep -Fxq "$hook" "$rc"; then
            if [[ -s $rc && -n $(tail -c 1 "$rc") ]]; then printf '\n' >> "$rc"; fi
            printf '%s\n' "$hook" >> "$rc"
        fi
    done
    info 'Proxy saved. Open a new shell or run: source ~/.config/dev-container/proxy.sh'
}
restore() {
    local rc
    [[ ! -L $dir && ! -L $config ]] || fail "Unsafe proxy config path"
    if [[ -e $config ]] && ! grep -Fxq '# Managed by dev-container' "$config"; then fail "Unmanaged proxy file. Refusing to delete."; fi
    rm -f -- "$config"
    for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
        if [[ -f $rc ]] && grep -Fxq "$hook" "$rc"; then
            # Keep unrelated lines, permissions and symlinks.
            local tmp
            tmp=$(mktemp)
            grep -Fxv "$hook" "$rc" > "$tmp" || [[ $? == 1 ]]
            cat "$tmp" > "$rc"
            rm -f -- "$tmp"
        fi
    done
    info "Proxy override removed. Start a new login session to clear inherited variables."
}
case "${1:-}" in
    -s|--set)
        url=${2:-}
        if [[ -z $url ]]; then url=$(detect) || fail "No working proxy detected. Supply an explicit URL."; fi
        set_proxy "$url" ;;
    -u|--unset|--restore) restore ;;
    -st|--status)
        if [[ -f $config ]]; then echo "Saved proxy: configured"; else echo "Saved proxy: none"; fi
        if [[ -n ${HTTPS_PROXY:-${https_proxy:-${HTTP_PROXY:-${http_proxy:-}}}} ]]; then
            echo "Shell proxy: configured"
        else echo "Shell proxy: none"; fi ;;
    -ad|--auto) detect ;;
    -t|--test)
        url=${HTTPS_PROXY:-${https_proxy:-${HTTP_PROXY:-${http_proxy:-}}}}
        [[ -n $url ]] || fail "No active proxy in this shell"
        test_url "$url" || fail "Proxy check failed"
        info "Proxy check passed" ;;
    -h|--help) echo 'Usage: set_proxy.sh --set [URL] | --auto | --unset | --restore | --status | --test' ;;
    *) fail "Unknown option. See --help." ;;
esac
