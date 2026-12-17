# Build cache belongs to a whole engine. Only allow pruning in a private store
# initialized by this checkout. Never adopt an existing unmarked data root.
claim_cache_scope() {
    local marker="$runtime_dir/cache-owner"
    if [[ ! -e $marker && ! -L $marker && ! -e $data_root ]]; then
        ( set -C; umask 077; printf '%s\n' "$project_id" > "$marker" ) 2>/dev/null || true
    fi
    if [[ -e $marker && $(cat "$marker") != "$project_id" ]]; then
        die "Storage belongs to another project. Choose a dedicated --storage-dir."
    fi
}

disk_usage() {
    local path
    "${engine[@]}" system df
    if [[ $storage == project ]]; then
        log "Runtime storage: $runtime_dir"
        df -h "$runtime_dir"
        df -i "$runtime_dir"
    fi
    for path in "$container_home_dir" "$container_workspace_dir"; do
        if [[ -d $path ]]; then du -sh -- "$path"; fi
    done
}

clean_cache() {
    [[ $storage == project ]] || die "Cache cleanup requires project storage"
    local marker="$runtime_dir/cache-owner"
    [[ -f $marker && ! -L $marker && $(cat "$marker") == "$project_id" ]] ||
        die "Cannot confirm exclusive project storage. Refusing cleanup in an unmarked or shared store."
    verify_runtime_root
    local -a prune
    if [[ $container_runtime == docker ]]; then
        prune=(builder prune --force --filter until=24h)
    else
        prune=(image prune --force --filter "label=devcontainer.project=$project_id" --filter until=24h)
    fi
    log "Scope: $runtime_dir. Unused build cache (Docker) or dangling project images (Podman) older than 24 hours."
    "${engine[@]}" system df
    if [[ $dry_run == true ]]; then
        printf 'Preview only. Planned command: '
        printf '%q ' "${engine[@]}" "${prune[@]}"
        printf '\n'
        return
    fi
    "${engine[@]}" "${prune[@]}"
}

# A saved location belongs to one checkout, machine and user, even on shared homes.
# The two lines are data only. Never source a configuration as shell code.
resolve_storage_defaults() {
    local base=${XDG_CONFIG_HOME:-}
    local -a fields
    [[ $base == /* ]] || base="$HOME/.config"
    storage_host_key=$(runtime_host_key)
    storage_profile_dir="$base/dev-container"
    storage_profile="$storage_profile_dir/docker-$storage_host_key-$host_user_id-$project_id.conf"
    case $action in
        init-storage|reset-storage)
            [[ $storage == project && ${container_runtime:-docker} == docker ]] ||
                die "Storage defaults require project Docker"
            container_runtime=docker
            if [[ $action == reset-storage ]]; then
                [[ -z $storage_dir && -z $storage_driver ]] || die "Reset takes no storage path or driver"
                if [[ -e $storage_profile || -L $storage_profile ]]; then
                    private_directory "$storage_profile_dir"
                    unlink "$storage_profile"
                fi
                log "Cleared Docker defaults only. Runtime data is unchanged."
                exit 0
            fi
            [[ -n $storage_dir ]] || die "--init-storage requires --storage-dir DIR"
            return 0 ;;
    esac

    if [[ $storage == project && ${container_runtime:-docker} == docker &&
          ( -e $storage_profile || -L $storage_profile ) ]]; then
        container_runtime=docker
        if [[ -z $storage_dir ]]; then
            [[ -f $storage_profile && ! -L $storage_profile && -O $storage_profile &&
               ! -L $storage_profile_dir && -O $storage_profile_dir &&
               $(stat -c %a "$storage_profile_dir") == 700 ]] ||
                die "Unsafe Docker defaults: $storage_profile"
            mapfile -t fields < "$storage_profile"
            [[ ${#fields[@]} == 2 && ${fields[0]} == /* &&
               ${fields[1]} =~ ^(auto|overlay2|fuse-overlayfs|vfs)$ ]] ||
                die "Invalid Docker defaults. Use --reset-storage or --init-storage."
            storage_dir=${fields[0]}
            storage_driver=${storage_driver:-${fields[1]}}
            storage_profile_active=true
            [[ -d $storage_dir && $(realpath -e -- "$storage_dir") == "$storage_dir" ]] ||
                die "Saved Docker directory unavailable: $storage_dir. Check the mount or use --reset-storage."
        fi
    fi
    storage_dir=${storage_dir:-"$project_dir/.runtime"}
}

save_storage_defaults() (
    local existing tmp
    [[ $storage_dir != *$'\n'* ]] || die "Storage path must fit on one line"
    private_directory "$storage_dir"
    if [[ -e $runtime_dir || -L $runtime_dir ]]; then
        private_directory "$runtime_dir"
        [[ ! -L $data_root ]] || die "Unexpected symlink at $data_root"
        if [[ -f $runtime_dir/cache-owner && $(cat "$runtime_dir/cache-owner") != "$project_id" ]]; then
            die "Storage belongs to another project"
        fi
        existing=$(existing_docker_driver)
        [[ -z $existing || $storage_driver == auto || $existing == "$storage_driver" ]] ||
            die "Existing Docker data uses $existing. Use a fresh --storage-dir for $storage_driver."
    fi
    private_directory "$storage_profile_dir"
    tmp=$(mktemp "$storage_profile_dir/.storage.XXXXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    printf '%s\n' "$storage_dir" "$storage_driver" > "$tmp"
    mv -T -- "$tmp" "$storage_profile"
    log "Saved Docker defaults: $storage_profile"
    log "Storage: $storage_dir ($storage_driver). No daemon started or data migrated."
)
