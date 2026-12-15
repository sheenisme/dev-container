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
