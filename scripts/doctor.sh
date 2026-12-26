# Read-only host checks. No daemon startup, pull, or workspace creation.
doctor() {
    local path driver fs tool endpoint available
    log "Host: $(uname -srm), runtime: $container_runtime ($storage)"
    for tool in "$container_runtime" flock python3; do
        command -v "$tool" || warn "Missing $tool"
    done
    if [[ $private_docker == true ]]; then
        command -v dockerd || warn "Missing dockerd"
        [[ $host_user_id == 0 ]] || warn "Project Docker needs root"
    fi
    if [[ $storage == project ]]; then
        path=$runtime_dir
        while [[ ! -d $path ]]; do path=$(dirname "$path"); done
        fs=$(runtime_fs_type "$path")
        log "Storage: $data_root ($fs)"
        df -h "$path"
        df -i "$path"
        [[ -w $path ]] || warn "Storage parent is not writable"
        if [[ -d $storage_dir && ( ! -O $storage_dir || $(stat -c %a "$storage_dir") != 700 ) ]]; then
            warn "Storage directory must be owned by you and mode 700"
        fi
        if [[ -f $runtime_dir/cache-owner && $(cat "$runtime_dir/cache-owner") != "$project_id" ]]; then
            warn "Storage belongs to another project"
        fi
        if fuse_available; then log "FUSE available"; else warn "fuse-overlayfs or /dev/fuse unavailable"; fi
        if [[ $private_docker == true ]]; then
            driver=$(existing_docker_driver) || driver=unknown
            if [[ -n $driver ]]; then
                log "Existing Docker driver: $driver"
                [[ $storage_driver == auto || $driver == "$storage_driver" ]] || warn "Requested driver differs"
            else
                driver=$storage_driver
                if [[ $driver == auto ]]; then
                    driver=overlay2
                    if network_storage "$fs"; then
                        if fuse_available; then driver=fuse-overlayfs; else driver=vfs; fi
                    fi
                fi
                log "Expected first Docker driver: $driver"
            fi
            [[ $driver != vfs ]] || warn "VFS copies layers. Consider a dedicated local --storage-dir"
            [[ ! -S $docker_socket ]] || log "Project Docker socket present"
        elif network_storage "$fs"; then
            warn "Network storage: rootless Podman requires local --storage-dir"
        fi
    fi
    path=$workspace_dir
    while [[ ! -d $path ]]; do path=$(dirname "$path"); done
    log "Workspace: $workspace_dir"
    [[ -w $path ]] || warn "Workspace parent is not writable"
    df -h "$path"
    if [[ -n $(ascend_runtime_path) ]]; then log "Ascend Docker Runtime installed: $(ascend_runtime_path)"; fi
    if cann_available; then log "Host CANN development toolkit available"; else log "Host CANN toolkit not detected"; fi
    available=$(ascend_inventory | paste -sd, -)
    log "Ascend IDs: ${available:-none}"
    if [[ -n $available ]]; then
        for path in /dev/davinci_manager /dev/devmm_svm /dev/hisi_hdc; do
            device_node "$path" || warn "Missing Ascend control device $path"
        done
        ascend_driver_available || warn "Missing Ascend driver libraries"
        log "Ascend IDs indicate device nodes. Run setup.sh --components for a running environment to check driver access."
        if [[ -r /proc/uda/namespace_node ]]; then
            local mapped
            mapped=$(awk '/^ns_id / {allocated=($2 < 128)} allocated && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {print $2}' /proc/uda/namespace_node | sort -nu | paste -sd, -)
            if [[ -n $mapped ]]; then warn "Ascend devices mapped in other namespaces: $mapped. Check allocation before use."; fi
        fi
    fi
    command -v nvidia-container-runtime || command -v nvidia-ctk || warn "No local NVIDIA runtime or CDI tool"
    if [[ $ssh_host_port == 0 ]]; then
        log "SSH: automatic port"
    elif command -v python3 >/dev/null; then
        python3 - "$ssh_bind_address" "$ssh_host_port" <<'PY' || warn "SSH address or port unavailable"
import socket, sys
host = sys.argv[1].strip('[]')
try:
    with socket.socket(socket.AF_INET6 if ':' in host else socket.AF_INET) as sock:
        sock.bind((host, int(sys.argv[2])))
        print("SSH bind available", sock.getsockname())
except OSError as exc:
    sys.exit(str(exc))
PY
    fi
    if [[ -n $http_proxy || -n $https_proxy ]]; then log "Proxy configured"; fi
    if [[ $check_network == true ]]; then
        for endpoint in "$@"; do
            curl -fsSI --max-time 8 "$endpoint" >/dev/null && log "Reachable: $endpoint" || warn "Check $endpoint or proxy"
        done
    fi
}
