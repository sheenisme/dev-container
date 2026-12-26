# Sourced by setup.sh. Keep the existing client context untouched outside this process.
network_storage() {
    case "${1,,}" in nfs*|cifs*|smb*|lustre*|leofs*|fuse.*) return 0 ;; *) return 1 ;; esac
}

runtime_fs_type() {
    local dir=$1 fstype
    fstype=$(stat -f -c %T "$dir" 2>/dev/null || true)
    if [[ -z $fstype || ${fstype^^} == UNKNOWN* ]]; then
        fstype=$(df -PT "$dir" 2>/dev/null | awk 'NR==2 {print $2}' || true)
    fi
    printf '%s' "$fstype"
}

runtime_host_key() {
    # A shared checkout must never point two hosts or users at the same layer database.
    local machine
    machine=$(cat /etc/machine-id 2>/dev/null || true)
    if [[ ! $machine =~ ^[0-9a-f]{32}$ || $machine == 00000000000000000000000000000000 ]]; then
        warn "Invalid machine ID. Using hostname for storage isolation. Ensure unique hostnames on shared storage."
        machine=$(hostname)
        [[ -n $machine ]] || die "Missing host identity"
    fi
    printf '%s\n' "$machine" | sha256sum | cut -c1-12
}

runtime_paths() {
    engine=("$container_runtime")
    private_docker=false
    if [[ $storage == system ]]; then return; fi

    local host_key key run_base
    host_key=${storage_host_key:-$(runtime_host_key)}
    runtime_dir="$storage_dir/$container_runtime-$host_key-$host_user_id"
    data_root="$runtime_dir/data"
    key=$(printf '%s' "$runtime_dir" | sha256sum | cut -c1-16)
    run_base=/run
    if [[ $host_user_id != 0 ]]; then run_base=${XDG_RUNTIME_DIR:-/tmp}; fi
    # Unix sockets have a short path limit. Keep locks and live state off NFS.
    run_dir="$run_base/dev-container-$key"
    if [[ $container_runtime == docker ]]; then
        private_docker=true
        docker_socket="$run_dir/docker.sock"
        engine+=(--host "unix://$docker_socket")
    else
        engine+=(--remote=false --root "$data_root" --runroot "$run_dir/runroot" --tmpdir "$run_dir/tmp")
    fi
}

private_directory() {
    local dir=$1
    [[ ! -L $dir ]] || die "Unexpected symlink in runtime storage: $dir"
    (umask 077; mkdir -p -- "$dir")
    [[ -O $dir && $(stat -c %a "$dir") == 700 ]] ||
        die "Runtime directory must be private (owned by the current user, mode 700): $dir"
}

verify_runtime_root() {
    local format actual
    if [[ $container_runtime == docker ]]; then format='{{.DockerRootDir}}'; else format='{{.Store.GraphRoot}}'; fi
    actual=$("${engine[@]}" info --format "$format") || die "Cannot inspect project $container_runtime"
    [[ $actual == "$data_root" ]] || die "Wrong runtime data root: expected $data_root, got $actual"
}

fuse_available() {
    command -v fuse-overlayfs >/dev/null && [[ -c /dev/fuse && -r /dev/fuse && -w /dev/fuse ]]
}

# Docker stores image metadata per driver. Switching an initialized store would
# hide its existing images and containers, even when dockerd can start.
existing_docker_driver() {
    local path driver=""
    for path in "$data_root"/image/*; do
        [[ -d $path ]] || continue
        [[ -z $driver ]] || die "Multiple Docker drivers found in $data_root. Use a fresh --storage-dir."
        driver=${path##*/}
        case "$driver" in
            overlay2|fuse-overlayfs|vfs) ;;
            *) die "Unknown Docker driver $driver in $data_root. Use a fresh --storage-dir." ;;
        esac
    done
    if [[ -z $driver ]]; then
        for path in "$data_root"/{containers,overlay2,fuse-overlayfs,vfs/dir}/*; do
            [[ ! -e $path ]] || die "Cannot identify the existing Docker storage driver in $data_root. Use a fresh --storage-dir."
        done
    fi
    printf '%s' "$driver"
}

ascend_runtime_path() {
    local path
    path=$(command -v ascend-docker-runtime || true)
    if [[ -z $path ]]; then path=/usr/local/Ascend/Ascend-Docker-Runtime/ascend-docker-runtime; fi
    if [[ -f $path && -x $path ]]; then printf '%s' "$path"; fi
}

start_project_docker() (
    # Serialize only startup. The background daemon must not inherit the lock.
    exec 9>"$run_dir/start.lock"
    flock -w 60 9 || die "Timed out waiting for the project Docker lock"
    local pid i driver=$storage_driver existing log_file="$runtime_dir/dockerd.log" offset failure ns_key
    ns_key=${run_dir##*/dev-container-}
    if "${engine[@]}" info >/dev/null 2>&1; then
        if [[ $driver != auto ]]; then
            existing=$("${engine[@]}" info --format '{{.Driver}}')
            [[ $driver == "$existing" ]] || die "Project Docker is running with $existing. Use a fresh --storage-dir for $driver."
        fi
        return
    fi
    command -v dockerd >/dev/null || die "Project storage requires a local dockerd executable"
    if [[ -f $run_dir/docker.pid ]]; then
        pid=$(cat "$run_dir/docker.pid")
        if [[ $pid =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null; then
            die "Project Docker process $pid is already starting or unavailable. Check $runtime_dir/dockerd.log"
        fi
    fi
    existing=$(existing_docker_driver) || exit 1
    if [[ -n $existing ]]; then
        [[ $driver == auto || $driver == "$existing" ]] ||
            die "Existing Docker data uses $existing. Use a fresh --storage-dir for $driver."
        driver=$existing
    elif [[ $driver == auto ]]; then
        driver=overlay2
        if [[ $network_fs == true ]]; then driver=fuse-overlayfs; fi
    fi
    # Use dockerd's own managed containerd and keep all persistent layers under data-root.
    # Register installed accelerator runtimes only in this private daemon.
    local nvidia_runtime ascend_binary
    ascend_binary=$(ascend_runtime_path)
    nvidia_runtime=$(command -v nvidia-container-runtime || true)
    printf '%s\n' '{"features":{"containerd-snapshotter":false}}' > "$run_dir/daemon.json"
    local -a args=(
        --config-file="$run_dir/daemon.json" --data-root="$data_root"
        --exec-root="$run_dir/exec" --pidfile="$run_dir/docker.pid"
        --host="unix://$docker_socket" --group=root
        --containerd-namespace="dev-container-$ns_key"
        --containerd-plugins-namespace="dev-container-$ns_key-plugins"
        --bridge=none --iptables=false --ip6tables=false --ip-forward=false --ip-masq=false
    )
    if [[ -n $ascend_binary ]]; then args+=("--add-runtime=ascend=$ascend_binary"); fi
    if [[ -n $nvidia_runtime ]]; then args+=("--add-runtime=nvidia=$nvidia_runtime"); fi
    while :; do
        if [[ $driver == fuse-overlayfs ]] && ! fuse_available; then
            if [[ $storage_driver != auto || -n $existing ]]; then
                die "Project Docker requires fuse-overlayfs and access to /dev/fuse for this driver. Check the host or use a fresh --storage-dir on a local disk."
            fi
            warn "fuse-overlayfs or /dev/fuse is unavailable. Falling back to vfs in $data_root."
            driver=vfs
        fi
        if [[ $driver == vfs ]]; then
            warn "Docker vfs copies each layer. Builds can be slow and require much more space on $data_root."
        fi
        log "Starting project Docker ($driver) under $runtime_dir" >&2
        # Only inspect this attempt. A prior overlay error must not mask a new failure.
        offset=0
        if [[ -f $log_file ]]; then offset=$(stat -c %s "$log_file"); fi
        DOCKER_TMPDIR="$TMPDIR" nohup dockerd "${args[@]}" --storage-driver="$driver" 9>&- </dev/null >>"$log_file" 2>&1 &
        pid=$!
        for ((i=0; i<120; i++)); do
            if "${engine[@]}" info >/dev/null 2>&1; then return; fi
            if ! kill -0 "$pid" 2>/dev/null; then break; fi
            sleep 0.5
        done
        if kill -0 "$pid" 2>/dev/null; then
            die "Project Docker startup timed out. Check $log_file"
        fi
        wait "$pid" || true
        failure=$(tail -c "+$((offset + 1))" "$log_file" | tail -n 12)
        if [[ $storage_driver == auto && $driver != vfs && -z $existing &&
              $failure == *"error initializing graphdriver: driver not supported: $driver"* ]]; then
            existing=$(existing_docker_driver) || exit 1
            if [[ -z $existing ]]; then
                warn "$driver is unsupported on $data_root ($(stat -f -c %T "$runtime_dir"))."
                if [[ $driver == overlay2 ]]; then driver=fuse-overlayfs; else driver=vfs; fi
                continue
            fi
        fi
        error "Project Docker ($driver) failed: ${failure##*$'\n'}"
        die "See $log_file. To change drivers without affecting existing data, use a fresh --storage-dir on a local disk."
    done
)

stop_project_docker() (
    exec 9>"$run_dir/start.lock"
    flock -w 60 9 || die "Timed out waiting for the project Docker lock"
    local pid i running
    if [[ ! -f $run_dir/docker.pid ]]; then log "Project Docker is not running"; return; fi
    verify_runtime_root
    pid=$(cat "$run_dir/docker.pid")
    [[ $pid =~ ^[1-9][0-9]*$ ]] && [[ $(cat "/proc/$pid/comm") == dockerd ]] &&
        grep -Fzxq -- "--data-root=$data_root" "/proc/$pid/cmdline" &&
        grep -Fzxq -- "--host=unix://$docker_socket" "/proc/$pid/cmdline" ||
        die "Cannot verify project dockerd PID. Refusing to signal it."
    running=$("${engine[@]}" ps -q)
    [[ -z $running ]] || die "Project containers are running. Stop them before stopping their daemon."
    kill -TERM "$pid"
    for ((i=0; i<60; i++)); do
        if [[ ! -e $run_dir/docker.pid ]]; then log "Project Docker stopped"; return; fi
        sleep 0.5
    done
    die "Project Docker is still shutting down. Check $runtime_dir/dockerd.log"
)

prepare_runtime() {
    command -v "$container_runtime" >/dev/null || die "$container_runtime is not installed"
    if [[ $storage == system ]]; then
        "${engine[@]}" info >/dev/null || die "System $container_runtime is unavailable"
        return
    fi
    if [[ $private_docker == true && $host_user_id != 0 ]]; then
        die "Project dockerd requires Linux root. Use local Podman as a non-root user, or explicitly select --storage system."
    fi
    private_directory "$storage_dir"
    private_directory "$runtime_dir"
    private_directory "$run_dir"
    private_directory "$runtime_dir/tmp"
    [[ ! -L $data_root ]] || die "Unexpected symlink at $data_root"
    claim_cache_scope
    export TMPDIR="$runtime_dir/tmp"
    export XDG_CACHE_HOME="$runtime_dir/cache"
    unset DOCKER_CONTEXT DOCKER_HOST DOCKER_TLS DOCKER_TLS_VERIFY DOCKER_CERT_PATH BUILDX_BUILDER BUILDKIT_HOST
    unset CONTAINER_HOST CONTAINER_CONNECTION CONTAINER_SSHKEY
    if [[ $action == daemon-stop ]]; then stop_project_docker; return; fi

    local network_fs=false
    if network_storage "$(runtime_fs_type "$runtime_dir")"; then network_fs=true; fi
    if [[ $network_fs == true && $private_docker != true ]]; then
        if [[ $host_user_id != 0 ]]; then
            die "Rootless Podman needs local storage. Use --storage-dir /path/on/a/local/disk"
        fi
        fuse_available ||
            die "Network storage requires fuse-overlayfs and /dev/fuse. Choose a local --storage-dir otherwise."
    fi
    if [[ $private_docker == true ]]; then
        export BUILDX_CONFIG="$runtime_dir/buildx"
        start_project_docker
    elif [[ $network_fs == true ]]; then
        engine+=(--storage-driver=overlay --storage-opt="overlay.mount_program=$(command -v fuse-overlayfs)")
    fi
    verify_runtime_root
}
