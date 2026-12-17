# Host side. Accept a single plain OpenSSH public key, never an authorized_keys
# options line or a private key. Validate the key itself, not just its prefix.
read_public_key() {
    local file=$1
    [[ -f $file && -r $file && $(stat -Lc %s -- "$file") -le 16384 ]] || return 1
    public_key=$(LC_ALL=C awk '
        { sub(/\r$/, ""); gsub(/\t/, " ") }
        /^[[:space:]]*$/ { next }
        ++n > 1 || $1 !~ /^(ssh-|ecdsa-|sk-)/ || NF < 2 || /[[:cntrl:]]/ { exit 1 }
        { print $1 " " $2 }
        END { if (n != 1) exit 1 }
    ' "$file") || return 1
    printf '%s\n' "$public_key" | ssh-keygen -lf - >/dev/null 2>&1
}

resolve_public_key() {
    local candidate choice i
    local -a matches=()
    if ! command -v ssh-keygen >/dev/null; then
        if [[ ${1:-} == optional ]]; then
            warn "Skipping automatic SSH key discovery: ssh-keygen unavailable"
            ssh_key=""
            return 0
        fi
        die "Install OpenSSH ssh-keygen to validate a public key"
    fi
    if [[ $ssh_key == auto ]]; then
        # Limit discovery to public files. Explicit paths can have any name.
        for candidate in "$HOME"/.ssh/*.pub; do
            if read_public_key "$candidate"; then matches+=("$candidate"); fi
        done
        case ${#matches[@]} in
            0) if [[ ${1:-} == optional ]]; then ssh_key=""; return 0; fi
               die "No valid ~/.ssh/*.pub key found. Specify an OpenSSH public key path." ;;
            1) ssh_key=${matches[0]} ;;
            *) if [[ ${action:-} == config ]]; then
                   ssh_key_preview="multiple keys found; choose --ssh-key FILE or --ssh-key none at creation"
                   return 0
               fi
               for i in "${!matches[@]}"; do
                   printf '%d) %q\n' "$((i+1))" "${matches[i]}" >&2
               done
               if [[ ! -t 0 ]]; then
                   die "Multiple public keys. Specify a file explicitly. At creation use --ssh-key none to skip."
               fi
               read -r -p "Select one SSH public key by number: " choice || die "No key selected"
               [[ $choice =~ ^[1-9][0-9]{0,6}$ ]] && ((choice <= ${#matches[@]})) || die "Invalid key number"
               ssh_key=${matches[choice-1]} ;;
        esac
    fi
    read_public_key "$ssh_key" || die "Expected one valid OpenSSH public key in $ssh_key"
    ssh_key=$(realpath -- "$ssh_key")
    log "SSH public key: $ssh_key"
}

add_ssh_key() {
    require_container
    [[ $("${engine[@]}" inspect -f '{{.State.Running}}' "$current_id") == true ]] ||
        die "Start $container_name before adding a public key"
    printf '%s\n' "$public_key" | "${engine[@]}" exec -i -u "$container_user_name" "$current_id" \
        /usr/bin/python3 -I -c "$(<"$project_dir/scripts/container/add-ssh-key.py")" "/home/$container_user_name"
    query_ip
}
