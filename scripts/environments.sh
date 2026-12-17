# Sourced by setup.sh. Scope managed operations to an exact project, user and workspace.
environment_identity() {
    container_name=${env_name:-dev_${os_version}_${build_mode}_${container_user_name}}
    container_home_dir="$workspace_dir/homes/$container_name"
    container_workspace_dir="$workspace_dir/$container_name"
    project_id=$(printf '%s' "$project_dir" | sha256sum | cut -d' ' -f1)
    workspace_id=$(printf '%s' "$workspace_dir" | sha256sum | cut -d' ' -f1)
    scope=("devcontainer.project=$project_id" "devcontainer.owner=$host_user_id" "devcontainer.workspace=$workspace_id")
}

# Serialize lifecycle changes for the same name. Portable images can change
# the selected name, so lock only after resolving their metadata.
with_environment_lock() (
    local dir
    if [[ $storage == project ]]; then
        dir=$run_dir
    else
        dir="${XDG_RUNTIME_DIR:-/tmp}/dev-container-locks-$host_user_id"
        private_directory "$dir"
    fi
    exec 8>"$dir/environment-$container_name.lock"
    flock -n 8 || die "Another operation is managing $container_name"
    # Retain the lock here, but never pass it to Podman's long-lived monitors.
    (exec 8>&-; "$@")
)

# Do not use name substring filters for destructive commands. Resolve once, then use the ID.
lookup_container() {
    local rows
    rows=$("${engine[@]}" ps -a --no-trunc --format '{{.ID}} {{.Names}}') || die "Cannot list containers"
    current_id=$(awk -v name="$container_name" '"x" $2 == "x" name {print $1}' <<< "$rows")
    if [[ -z $current_id ]]; then return 0; fi
    [[ $current_id =~ ^[0-9a-f]{64}$ ]] || die "Cannot resolve a unique container ID for $container_name"
    local identity
    identity=$("${engine[@]}" container inspect --format '{{index .Config.Labels "devcontainer.project"}} {{index .Config.Labels "devcontainer.owner"}} {{index .Config.Labels "devcontainer.workspace"}} {{index .Config.Labels "devcontainer.environment"}}' "$current_id") ||
        die "Cannot verify ownership of $container_name"
    [[ $identity == "$project_id $host_user_id $workspace_id $container_name" ]] ||
        die "Refusing to manage $container_name. Missing or mismatched ownership labels. Check -w or use a different --name. Back up legacy containers before migrating."
}

require_container() {
    lookup_container
    [[ -n $current_id ]] || die "No such environment: $container_name"
}

list_environments() {
    local label filters=()
    for label in "${scope[@]}"; do filters+=(--filter "label=$label"); done
    "${engine[@]}" ps -a "${filters[@]}" --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
}

# Refresh only this runtime's section. Other runtimes may share the workspace.
write_environment_log() (
    local file="$workspace_dir/environments.log" tmp key ids id row name state os mode source endpoint
    local host port label filters=()
    [[ -d $workspace_dir ]] || return 0
    umask 077
    exec 9<"$workspace_dir" || return 1
    flock -w 5 9 || return 1
    [[ ! -L $file && ( ! -e $file || ( -f $file && -O $file ) ) ]] || return 1
    key="# runtime $container_runtime $storage $(printf '%s\n' "$project_id" "$host_user_id" "${runtime_dir:-system}" | sha256sum | cut -c1-12)"
    tmp=$(mktemp "$workspace_dir/.environments.XXXXXXXX") || return 1
    trap 'rm -f -- "$tmp"' EXIT
    if [[ -s $file ]]; then
        grep -q '^# runtime ' "$file" || return 1
        awk -v key="$key" '/^# runtime / {skip=($0==key)} !skip' "$file" > "$tmp" || return 1
    fi
    for label in "${scope[@]}"; do filters+=(--filter "label=$label"); done
    ids=$("${engine[@]}" ps -aq --no-trunc "${filters[@]}") || return 1
    {
        printf '%s\nHost  %s    Updated  %s\nWorkspace  %s\n' "$key" "$(hostname)" "$(date -Is)" "$workspace_dir"
        if [[ -z $ids ]]; then printf '  No environments\n'; fi
        for id in $ids; do
            [[ $id =~ ^[0-9a-f]{64}$ ]] || return 1
            row=$("${engine[@]}" inspect -f '{{.Name}}|{{.State.Status}}|{{index .Config.Labels "os_version"}}|{{index .Config.Labels "build_mode"}}|{{index .Config.Labels "devcontainer.source"}}|{{index .Config.Labels "devcontainer.ssh"}}' "$id") || return 1
            IFS='|' read -r name state os mode source endpoint <<< "$row"
            name=${name#/}
            [[ $name =~ ^[a-z0-9][a-z0-9_-]*$ ]] || continue
            printf '\n[%s] %s  %s  %s  %s\n' "$name" "$state" "$os" "$mode" "$source"
            printf '  Home       %s/homes/%s\n  Workspace  %s/%s\n' "$workspace_dir" "$name" "$workspace_dir" "$name"
            if [[ $state != running ]]; then
                printf '  Start     '; printf ' %q' "${engine[@]}" start "$name"; printf '\n'
            fi
            if [[ $private_docker != true ]]; then
                endpoint=$("${engine[@]}" port "$id" 22/tcp 2>/dev/null | head -1)
            fi
            if [[ $endpoint == *:* ]]; then
                host=${endpoint%:*}
                host=${host#\[}
                host=${host%\]}
                port=${endpoint##*:}
                case $host in ''|0.0.0.0) host=127.0.0.1 ;; ::) host=::1 ;; esac
                printf '  SSH bind   %s\n  SSH        ssh -p %q %q\n' "$endpoint" "$port" "$container_user_name@$host"
            fi
            printf '  Shell     '; printf ' %q' "${engine[@]}" exec -it -u "$container_user_name" "$name" bash -l; printf '\n'
            printf '  Reset SSH/sudo password   '; printf ' %q' "${engine[@]}" exec -it -u 0 "$name" passwd "$container_user_name"; printf '\n'
        done
        printf '\n'
    } >> "$tmp" || return 1
    mv -fT -- "$tmp" "$file"
)

refresh_environment_log() {
    write_environment_log || warn "Could not refresh $workspace_dir/environments.log"
}

# A successful SSH banner inside the new container must come from a live sshd.
wait_for_sshd() {
    local id=$1 attempt
    for ((attempt=0; attempt<30; attempt++)); do
        if "${engine[@]}" exec "$id" timeout 3 bash -ec '
            grep -qx sshd /proc/1/comm
            exec 3<>"/dev/tcp/$1/$2"
            IFS= read -r -t 2 banner <&3
            [[ $banner == SSH-* ]]
        ' probe "$2" "$3" 2>/dev/null; then
            return 0
        fi
        [[ $("${engine[@]}" inspect -f '{{.State.Running}}' "$id") == true ]] || break
        sleep 1
    done
    error "SSH did not start in '$container_name'"
    "${engine[@]}" inspect -f 'status={{.State.Status}} exit={{.State.ExitCode}}' "$id" >&2 || true
    "${engine[@]}" logs --tail 50 "$id" >&2 || true
    return 1
}

# Only remove the new ID created by this transaction. A failed restore preserves
# the backup and prints the ID for recovery. Never erase shared bind mounts.
replace_container() (
    set -e
    local old=$current_id new="" running=false renamed=false host=127.0.0.1 port=22
    local backup="$container_name.rollback-$$"
    rollback() {
        local status=$?
        trap - EXIT INT TERM
        set +e
        if [[ $new =~ ^[a-f0-9]{64}$ ]]; then
            "${engine[@]}" rm -fv "$new" >/dev/null || warn "Failed to remove candidate $new"
        fi
        if [[ -n $old ]]; then
            if [[ $renamed == true ]]; then
                "${engine[@]}" rename "$old" "$container_name" || error "Restore name manually for backup $backup ($old)"
            fi
            if [[ $running == true ]]; then
                "${engine[@]}" start "$old" >/dev/null || error "Failed to restart previous container $old"
            fi
            warn "Replacement failed. Previous container retained as ID $old."
        fi
        exit "$status"
    }
    if [[ -n $old ]]; then
        running=$("${engine[@]}" inspect -f '{{.State.Running}}' "$old")
        [[ $running == true || $running == false ]] || die "Cannot determine previous state"
    fi
    trap rollback EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    if [[ -n $old ]]; then
        if [[ $running == true ]]; then "${engine[@]}" stop "$old" >/dev/null; fi
        "${engine[@]}" rename "$old" "$backup"
        renamed=true
    fi
    new=$("${engine[@]}" create "${run_args[@]}" "$image_id")
    [[ $new =~ ^[a-f0-9]{64}$ ]] || die "No valid ID returned for the candidate container"
    "${engine[@]}" start "$new" >/dev/null
    if [[ $private_docker == true ]]; then
        host=${ssh_bind_address#\[}
        host=${host%\]}
        case "$host" in 0.0.0.0) host=127.0.0.1 ;; ::) host=::1 ;; esac
        port=$ssh_host_port
    fi
    wait_for_sshd "$new" "$host" "$port"
    "${engine[@]}" exec -u "$container_user_name" "$new" sh -ec 'test -w "$1" && test -w "$1/workspace"' check "/home/$container_user_name"
    trap - EXIT INT TERM
    if [[ -n $old ]]; then
        "${engine[@]}" rm -v "$old" >/dev/null || warn "Old container $backup ($old) retained"
    fi
)
