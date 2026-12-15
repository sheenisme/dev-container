# Sourced by setup.sh. Keep the existing client context untouched outside this process.
runtime_paths() {
    engine=("$container_runtime")
    private_docker=false
    if [[ $storage == system ]]; then return; fi

    local host_key key run_base
    # A shared checkout must never point two hosts or users at the same layer database.
    host_key=$( (cat /etc/machine-id 2>/dev/null || hostname) | sha256sum | cut -c1-12)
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

start_project_docker() (
    # Serialize only startup. The background daemon must not inherit the lock.
    exec 9>"$run_dir/start.lock"
    flock -w 60 9 || die "Timed out waiting for the project Docker lock"
    if "${engine[@]}" info >/dev/null 2>&1; then return; fi
    command -v dockerd >/dev/null || die "Project storage requires a local dockerd executable"
    local pid i driver=overlay2
    if [[ -f $run_dir/docker.pid ]]; then
        pid=$(cat "$run_dir/docker.pid")
        if [[ $pid =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null; then
            die "Project Docker process $pid is already starting or unavailable. Check $runtime_dir/dockerd.log"
        fi
    fi
    if [[ $network_fs == true ]]; then driver=fuse-overlayfs; fi
    # Use dockerd's own managed containerd and keep all persistent layers under data-root.
    printf '%s\n' '{"features":{"containerd-snapshotter":false}}' > "$run_dir/daemon.json"
    local -a args=(
        --config-file="$run_dir/daemon.json" --data-root="$data_root"
        --exec-root="$run_dir/exec" --pidfile="$run_dir/docker.pid"
        --host="unix://$docker_socket" --group=root --storage-driver="$driver"
        --bridge=none --iptables=false --ip6tables=false --ip-forward=false --ip-masq=false
    )
    log "Starting project Docker ($driver) under $runtime_dir" >&2
    DOCKER_TMPDIR="$TMPDIR" nohup dockerd "${args[@]}" 9>&- </dev/null >>"$runtime_dir/dockerd.log" 2>&1 &
    pid=$!
    for ((i=0; i<120; i++)); do
        if "${engine[@]}" info >/dev/null 2>&1; then return; fi
        if ! kill -0 "$pid" 2>/dev/null; then break; fi
        sleep 0.5
    done
    die "Project Docker did not start. See $runtime_dir/dockerd.log"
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
    export TMPDIR="$runtime_dir/tmp"
    export XDG_CACHE_HOME="$runtime_dir/cache"
    unset DOCKER_CONTEXT DOCKER_HOST DOCKER_TLS DOCKER_TLS_VERIFY DOCKER_CERT_PATH BUILDX_BUILDER BUILDKIT_HOST
    unset CONTAINER_HOST CONTAINER_CONNECTION CONTAINER_SSHKEY
    if [[ $action == daemon-stop ]]; then stop_project_docker; return; fi

    local network_fs=false
    case "$(stat -f -c %T "$runtime_dir")" in
        nfs*|cifs*|smb*|lustre*) network_fs=true ;;
    esac
    if [[ $network_fs == true ]]; then
        if [[ $host_user_id != 0 ]]; then
            die "Rootless Podman needs local storage. Use --storage-dir /path/on/a/local/disk"
        fi
        command -v fuse-overlayfs >/dev/null && [[ -c /dev/fuse ]] ||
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
