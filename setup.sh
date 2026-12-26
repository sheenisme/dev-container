#!/bin/bash

# -----------------------------------------------
# Development Container Environment Setup Script
# -----------------------------------------------

# Exit on any error
set -e
project_dir=$(cd -- "$(dirname -- "$0")" && pwd -P)
source "$project_dir/scripts/runtime.sh"
source "$project_dir/scripts/environments.sh"
source "$project_dir/scripts/gpu.sh"
source "$project_dir/scripts/storage.sh"
version=$(cat "$project_dir/VERSION")
env_name=""
replace=false
dry_run=false
gpu=auto
ascend=auto
ascend_runtime=auto
cann=auto
devices=()
strict_tools=false
check_network=false
source "$project_dir/scripts/devices.sh"
source "$project_dir/scripts/doctor.sh"
source "$project_dir/scripts/ssh-keys.sh"

# Operating System Configuration
declare -A OS_CONFIGS=(
    ["ubuntu2004"]="docker.io/library/ubuntu:20.04 ubuntu 20.04 focal"
    ["ubuntu2204"]="docker.io/library/ubuntu:22.04 ubuntu 22.04 jammy"
    ["ubuntu2404"]="docker.io/library/ubuntu:24.04 ubuntu 24.04 noble"
    ["centos7"]="docker.io/library/centos:7 centos 7 centos7"
    ["centos8"]="quay.io/centos/centos:stream8 centos 8 stream8"
)

# Default configuration
os_version="ubuntu2204"    # Default OS version
build_mode="full"          # Default build mode: slim, minimal or full

# Auto-detect configuration variables
host_user_name=$(whoami)                          # Auto-detect current user
host_user_id=$(id -u)                             # Get current user ID
host_group_id=$(id -g)                            # Get current user group ID
host_home_dir=$HOME
container_runtime=""
workspace_dir="$project_dir/workspace"
storage=project
storage_dir=""
storage_profile_active=false
storage_driver=""
container_user_name=sheen
ssh_bind_address=127.0.0.1
ssh_host_port=2222
region=auto
base_override=""
image_override=""
ssh_key=""
ssh_key_preview=""
ssh_loginuid=auto
privileged=true

# Network and proxy configuration (set if needed)
http_proxy="${HTTP_PROXY:-${http_proxy:-}}"                       # Use env var or empty
https_proxy="${HTTPS_PROXY:-${https_proxy:-}}"                     # Use env var or empty
no_proxy="${NO_PROXY:-${no_proxy:-localhost,127.0.0.1,::1}}"

log()   { printf '[INFO] %s\n' "$*"; }
warn()  { printf '[WARN] %s\n' "$*" >&2; }
error() { printf '[ERROR] %s\n' "$*" >&2; }
die()   { error "$@"; exit 1; }

valid_ipv6() {
    local address=$1 left right part
    local -a left_groups=() right_groups=() groups=()
    if [[ $address == *::* ]]; then
        left=${address%%::*}
        right=${address#*::}
        [[ $right != *::* ]] || return 1
        if [[ -n $left ]]; then IFS=: read -r -a left_groups <<< "$left"; fi
        if [[ -n $right ]]; then IFS=: read -r -a right_groups <<< "$right"; fi
        (( ${#left_groups[@]} + ${#right_groups[@]} < 8 )) || return 1
    else
        [[ $address != :* && $address != *: ]] || return 1
        IFS=: read -r -a groups <<< "$address"
        (( ${#groups[@]} == 8 )) || return 1
        left_groups=("${groups[@]}")
    fi
    for part in "${left_groups[@]}" "${right_groups[@]}"; do
        [[ $part =~ ^[a-fA-F0-9]{1,4}$ ]] || return 1
    done
}

show_usage() {
    cat <<EOF
Usage: $0 [OPTIONS] [ACTION]

Options:
  -o, --os VERSION         ubuntu2004, ubuntu2204 (default), ubuntu2404, centos7, centos8
  -m, --mode MODE          slim, minimal or full (default)
  -p, --container-runtime RUNTIME
                           docker or podman (prefer podman when installed)
      --name NAME          Environment name, with separate home, code and image tag
      --replace            Replace an owned container without prompting, with rollback
      --gpu SELECTOR       auto (default), none, all or comma-separated NVIDIA indices
      --ascend SELECTOR    auto (default), none, all or Ascend IDs such as 0,2
      --ascend-runtime MODE auto, native or manual (auto uses manual for privileged Docker)
      --cann MODE           auto (mount host CANN if installed), host (require) or none
      --check-cann          Compile and link the sample without accessing a device
      --check-ascend        Run ACLNN vector addition as container root (trusted environments only)
      --check-ascend-root   Alias for --check-ascend
      --check-ascend-user   Run the same test as the development user without sudo
      --device /dev/PATH   Pass a local device node (repeatable)
      --strict-tools       Require Full components when building
      --doctor             Offline host diagnostics (add --check-network for HTTP probes)
      --install-cli        Install dc in ~/.local/bin for this checkout
      --components         Show installed tools in a running environment
      --repair-tools       Retry missing Full home tools in a running environment
  -w, --workspace-dir DIR  Host root for homes and code (default: $project_dir/workspace)
      --storage MODE       project (default) or system (use existing service)
      --show-storage       Preview storage only, without SSH discovery or daemon startup
      --init-storage       Save --storage-dir and driver for project Docker on this host
      --reset-storage      Forget saved defaults only (keeps containers and images)
      --storage-dir DIR    Private project storage base (default: $project_dir/.runtime)
      --storage-driver NAME
                           Project Docker only: auto (default), overlay2, fuse-overlayfs or vfs
                           Auto keeps the storage path and can fall back to disk-intensive vfs
  -a, --ssh-bind-address IP
                           SSH bind IP (default 127.0.0.1)
  -P, --ssh-host-port PORT SSH host port (default 2222, 0 for random)
      --ssh-key FILE|auto|none
                           Default: auto-select a unique ~/.ssh/*.pub, or specify FILE or none
      --add-ssh-key FILE|auto
                           Authorize a key in a running environment without rebuilding
      --ssh-loginuid MODE  auto (probe inherited audit IDs) or strict (keep required PAM rule)
      --region REGION      auto (global then China), global or cn (China first)
      --base-image REF     Use only this base image, including a private mirror or digest
      --image REF          Local source image for -r, --push or --save
      --privileged         Enable privileged container access (default, trusted images only)
      --no-privileged      Disable privileged mode for any device configuration

Actions (choose one):
  -b, --build              Build, run and show SSH information (default)
  -r, --run                Run a local image without building
  -i, --ip                 Show container IP and SSH forwarding
  -s, --stop               Stop and remove the container
  -c, --config             Show configuration without connecting to the runtime
      --snapshot REF       Commit container changes to a local image (excludes mounts)
      --save FILE          Save the image to a new tar archive
      --load FILE          Load a single-image archive and run it
      --push REF           Tag and publish the image to a registry
      --pull REF           Download a trusted image and run it
      --engine CMD [ARGS]  Run a runtime command against the selected storage
      --daemon-stop        Stop only the idle project Docker daemon
      --list-envs          List containers owned by this project, user and workspace
      --list-images        List images built by this project
      --start | --halt     Start or stop without removing the environment
      --restart            Restart the selected container
      --shell | --logs     Open a user shell or show container logs
      --disk-usage         Runtime disk usage, free space, inodes, home and code
      --clean-cache        Clean unused project cache older than 24h (add --dry-run to preview)
      --version            Print the release version
  -l, --list               List supported operating systems
  -h, --help               Show this help

Project Docker runs a separate Linux dockerd as root, without modifying host
bridges or firewall rules. It uses host networking with a dedicated SSH port.
HTTP_PROXY and HTTPS_PROXY apply to build steps and new project Docker daemons.
Example: $0 -p docker -o ubuntu2404 -m full -P 0
EOF
}

# Function to list available OS versions
list_os_versions() {
    echo "Available OS versions:"
    echo "  - ubuntu2004: Ubuntu 20.04 (Focal)"
    echo "  - ubuntu2204: Ubuntu 22.04 (Jammy)"
    echo "  - ubuntu2404: Ubuntu 24.04 (Noble)"
    echo "  - centos7:    CentOS 7"
    echo "  - centos8:    CentOS Stream 8"
}

show_storage() {
    echo "  Container runtime: $container_runtime"
    echo "  Storage: $storage"
    if [[ ${storage_profile_active:-false} == true ]]; then
        echo "  Saved Docker defaults: $storage_profile"
    fi
    if [[ $storage == project ]]; then
        echo "  Runtime data: $data_root"
        echo "  Runtime temp: $runtime_dir/tmp"
        if [[ $private_docker == true ]]; then
            echo "  Docker socket: $docker_socket"
            echo "  Docker storage driver preference: $storage_driver"
            echo "  Docker network: host"
        fi
    fi
}

show_config() {
    log "Current Configuration:"
    show_storage
    echo "  OS version: $os_version"
    echo "  Base image: $base_image"
    echo "  Source region: $region"
    echo "  Build mode: $build_mode"
    echo "  Host user: $host_user_name (UID: $host_user_id, GID: $host_group_id)"
    echo "  Host home: $host_home_dir"
    echo "  Workspace root: $workspace_dir"
    echo "  Container home: $workspace_dir/homes/$container_name -> /home/$container_user_name"
    echo "  Workspace: $workspace_dir/$container_name -> /home/$container_user_name/workspace"
    echo "  SSH bind address: $ssh_bind_address"
    echo "  SSH host port: $ssh_host_port"
    echo "  SSH loginuid: $ssh_loginuid"
    echo "  Image name: $image_name"
    echo "  Container name: $container_name"
    echo "  SSH public key mount: ${ssh_key_preview:-${ssh_key:-none}}"
    echo "  NVIDIA GPUs: $gpu"
    echo "  Privileged container: $privileged"
    echo "  Ascend NPUs: $ascend (runtime $ascend_runtime, CANN $cann)"
    echo "  Other devices: ${devices[*]:-none}"
    echo "  Container user: $container_user_name"
    if [[ -n $http_proxy ]]; then echo "  HTTP proxy configured"; fi
    if [[ -n $https_proxy ]]; then echo "  HTTPS proxy configured"; fi
}

# A bind mount hides the image's dotfiles and Miniconda. Seed an empty home
# once from a stopped container. Do not execute the image or overwrite user data.
initialize_home() (
    set -e
    local seed="" staging=""
    cleanup_seed() {
        if [[ -n $seed ]]; then "${engine[@]}" rm -v "$seed" >/dev/null || warn "Could not remove seed container $seed"; fi
        if [[ -n $staging ]]; then rm -rf -- "$staging"; fi
    }
    trap cleanup_seed EXIT

    log "Initializing $container_home_dir from $image_name"
    staging=$(mktemp -d "$workspace_dir/homes/.init.XXXXXXXX")
    seed=$("${engine[@]}" create "$image_id")
    [[ -n $seed ]] || die "Could not create the home initialization container"
    "${engine[@]}" cp "$seed:/home/$container_user_name/." "$staging"
    [[ ! -L $staging/.ssh && ! -L $staging/workspace ]] || die "Unexpected symlink in image home"
    mkdir -p -- "$staging/workspace" "$staging/.ssh"
    chmod 700 "$staging" "$staging/.ssh"
    if [[ $host_user_id == 0 ]]; then
        chown -hR 1000:1000 "$staging"
    fi
    # A failed copy leaves no half-populated home. rename refuses a non-empty target.
    mv -T -- "$staging" "$container_home_dir"
    staging=""
)

ensure_workspace() {
    [[ ! -L $workspace_dir/homes && ! -L $container_workspace_dir ]] || die "Refusing symlinked workspace directories"
    mkdir -p -- "$workspace_dir"
    mkdir -p -m 700 -- "$workspace_dir/homes"
    [[ ! -L $container_home_dir ]] || die "Refusing a symlink as the container home: $container_home_dir"
    if [[ ! -d $container_home_dir || -z $(ls -A -- "$container_home_dir") ]]; then
        initialize_home
    fi
    if [[ ! -d $container_workspace_dir ]]; then
        log "Creating workspace directory: $container_workspace_dir"
        mkdir -- "$container_workspace_dir"
        if [[ $host_user_id == 0 ]]; then
            chown 1000:1000 "$container_workspace_dir" || warn "Check workspace write access for UID 1000"
        fi
    fi
}

# FROM is resolved before any Dockerfile RUN instruction or build proxy can help.
select_base_image() {
    local ref
    local -a candidates=("$base_image") pull=("${engine[@]}" pull)
    if [ -z "$base_override" ]; then
        if [[ $base_image == docker.io/* ]]; then
            candidates+=("mirror.gcr.io/${base_image#docker.io/}")
        fi
        case "$region" in
            auto) candidates+=("m.daocloud.io/$base_image") ;;
            cn) candidates=("m.daocloud.io/$base_image" "${candidates[@]}") ;;
        esac
    fi

    for ref in "${candidates[@]}"; do
        if "${engine[@]}" image inspect "$ref" >/dev/null 2>&1; then
            log "Using cached base image: $ref"
            base_image=$ref
            return
        fi
    done
    if (( ${#candidates[@]} > 1 )) && command -v timeout >/dev/null; then
        pull=(timeout 90 "${pull[@]}")
    fi
    for ref in "${candidates[@]}"; do
        log "Pulling base image: $ref"
        if "${pull[@]}" "$ref"; then
            base_image=$ref
            return
        fi
        warn "Could not pull $ref"
    done
    die "No base image available. Check the runtime proxy or --base-image. Offline, use --start for an existing container, -r for a built image or --load FILE for an archive."
}

build_image() {
    iid=$(mktemp -d)
    trap 'rm -f -- "$iid/image"; rmdir -- "$iid"' EXIT
    select_base_image
    log "Building $image_name from $base_image"
    # Build arguments
    build_args=(
        --iidfile "$iid/image"
        --build-arg "STRICT_TOOLS=$strict_tools"
        --build-arg "BASE_IMAGE=${base_image}"
        --build-arg "DISTRO_NAME=${distro_name}"
        --build-arg "DISTRO_VERSION=${distro_version}"
        --build-arg "DISTRO_CODENAME=${distro_codename}"
        --build-arg "BUILD_MODE=${build_mode}"
        --build-arg "USER_NAME=${container_user_name}"
        --build-arg "SOURCE_REGION=$region"
        --label "devcontainer.project=$project_id"
        --label "devcontainer.owner=$host_user_id"
        --label "devcontainer.version=$version"
        --label "devcontainer.os=$os_version"
        --label "devcontainer.mode=$build_mode"
        -t "$image_name"
        --network host
    )

    if [ "$container_runtime" = podman ]; then
        build_args+=(--pull=never)
    fi

    # Add proxy arguments if set
    if [ -n "$http_proxy" ]; then
        build_args+=(--build-arg "HTTP_PROXY=$http_proxy" --build-arg "http_proxy=$http_proxy")
    fi
    if [ -n "$https_proxy" ]; then
        build_args+=(--build-arg "HTTPS_PROXY=$https_proxy" --build-arg "https_proxy=$https_proxy")
    fi

    # Build container image
    if "${engine[@]}" build "${build_args[@]}" "$project_dir"; then
        image_id=$(cat "$iid/image")
        log "Container image built successfully"
    else
        error "Container build failed"
        exit 1
    fi
}

# Function to run Docker container
run_container() {
    local current_id label image_id=${resolved_id:-}

    lookup_container
    if [[ -n $current_id && $replace != true ]]; then
        [[ -t 0 ]] || die "Environment exists. Use --replace to replace it or --name for a new one."
        warn "Back up unmounted changes before replacement."
        read -r -p "Replace $container_name? (y/N) "
        [[ $REPLY =~ ^[Yy]$ ]] || exit 0
    fi

    case $action in
        build) prepare_devices; build_image ;;
        run) prepare_devices ;;
        pull|load)
            if [[ -n $env_name ]]; then import_image; image_id=$resolved_id; fi ;;
    esac
    if [[ -z $image_id ]]; then
        image_id=$("${engine[@]}" image inspect --format "$image_id_format" "$image_name") || die "Missing local image: $image_name"
    fi
    [[ $image_id =~ ^(sha256:)?[a-f0-9]{64}$ ]] || die "Invalid image ID"
    # Finish initialization before removing a previous container.
    ensure_workspace
    log "Running container: $container_name via $container_runtime"

    # SSH port publish rule
    if [ "$ssh_host_port" = "0" ]; then
        # Random host port (Podman-compatible syntax)
        ssh_publish_rule="${ssh_bind_address}::22"
    else
        ssh_publish_rule="${ssh_bind_address}:${ssh_host_port}:22"
    fi

    # Podman maps the host owner of both bind mounts to the existing image user.
    # Keep PID 1 as root so it can create host keys and start sshd.
    local perms="$host_user_id:$host_group_id"
    local -a user_args=()
    if [[ $container_runtime == podman && $host_user_id != 0 ]]; then
        perms=1000:1000
        user_args=(--userns=keep-id:uid=1000,gid=1000 --user 0:0)
    fi
    run_args=(
        --cap-add=SYS_PTRACE
        --label "devcontainer.source=$image_name"
        --label "devcontainer.environment=$container_name"
        --label "devcontainer.version=$version"
        --name="$container_name"
        --hostname="$container_name"
        "${user_args[@]}" -e "HOST_PERMS=$perms"
        -e "DEV_SSH_LOGINUID=$ssh_loginuid"
        -e DEV_ASCEND= -e DEV_CANN=
        -e ASCEND_RT_VISIBLE_DEVICES= -e ASCEND_VISIBLE_DEVICES=
        --label "user=$container_user_name"
        --label "host_user=$host_user_name"
        --label "os_version=$os_version"
        --label "build_mode=$build_mode"
        -v "$container_home_dir:/home/$container_user_name"
        -v "$container_workspace_dir:/home/$container_user_name/workspace"
    )

    # Runtime applications need the same explicit proxy as image builds.
    # Keep loopback destinations direct so local services (e.g. Mihomo) work.
    if [[ -n $http_proxy ]]; then
        run_args+=(-e "HTTP_PROXY=$http_proxy" -e "http_proxy=$http_proxy")
    fi
    if [[ -n $https_proxy ]]; then
        run_args+=(-e "HTTPS_PROXY=$https_proxy" -e "https_proxy=$https_proxy")
    fi
    if [[ -n $http_proxy || -n $https_proxy ]]; then
        run_args+=(-e "NO_PROXY=$no_proxy" -e "no_proxy=$no_proxy")
    fi

    if [[ $private_docker == true ]]; then
        local entrypoint="$project_dir/scripts/container/entrypoint.sh"
        [[ -f $entrypoint && -x $entrypoint ]] || die "Missing or non-executable entrypoint: $entrypoint"
        # With no Docker bridge, sshd must bind directly to the requested endpoint.
        if [[ $ssh_host_port == 0 ]]; then
            ssh_host_port=$(python3 - "$ssh_bind_address" <<'PYPORT'
import socket, sys
host = sys.argv[1].strip('[]')
with socket.socket(socket.AF_INET6 if ':' in host else socket.AF_INET) as sock:
    sock.bind((host, 0))
    print(sock.getsockname()[1])
PYPORT
)
        fi
        log "Project Docker uses host networking. SSH will listen on $ssh_bind_address:$ssh_host_port"
        # Use the project's listener settings even for older snapshots.
        run_args+=(--network host --add-host "$container_name:127.0.1.1" --cap-drop=NET_RAW
            --entrypoint /usr/local/bin/dev-container-entrypoint
            -v "$entrypoint:/usr/local/bin/dev-container-entrypoint:ro"
            -v "$project_dir/scripts/container/ssh-loginuid.py:/usr/local/bin/dev-container-loginuid.py:ro"
            -e "DEV_SSH_LISTEN=$ssh_bind_address:$ssh_host_port"
            --label "devcontainer.ssh=$ssh_bind_address:$ssh_host_port")
    else
        run_args+=(-p "$ssh_publish_rule" -e DEV_SSH_LISTEN=)
    fi
    if [ "$privileged" = true ]; then
        run_args+=(--privileged)
    fi
    if [ -n "$ssh_key" ]; then
        run_args+=(-v "$ssh_key:/run/dev-container.pub:ro")
    fi

    for label in "${scope[@]}"; do run_args+=(--label "$label"); done
    run_args+=("${device_args[@]}")
    replace_container
    log "Container successfully created and started"
    if [[ $action == build ]]; then
        "${engine[@]}" exec -u "$container_user_name" "$container_name" dev-components "$build_mode" || warn "Component report unavailable"
    fi
    if [[ -z $ssh_key ]]; then
        if [[ ! -s $container_home_dir/.ssh/authorized_keys ]]; then
            warn "No SSH key supplied. Use --add-ssh-key FILE (or auto) with the same environment options."
        fi
        printf '[INFO] Set the SSH and sudo password with: '
        printf '%q ' "${engine[@]}" exec -it "$container_name" passwd "$container_user_name"
        printf '\n'
    fi
    query_ip
}

# Function to query and display container IP
query_ip() {
    require_container
    [[ $("${engine[@]}" inspect -f '{{.State.Running}}' "$current_id") == true ]] || die "$container_name is not running"

    # Get container IP address and forwarded SSH port
    container_ip=""
    port_mapping=""
    forwarded_host=""
    forwarded_port=""

    if [[ $private_docker == true ]]; then
        port_mapping=$("${engine[@]}" inspect -f '{{index .Config.Labels "devcontainer.ssh"}}' "$current_id")
    else
        container_ip=$("${engine[@]}" inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$current_id" 2>/dev/null || true)
        port_mapping=$("${engine[@]}" port "$current_id" 22/tcp 2>/dev/null | head -n 1 || true)
    fi
    if [ -n "$port_mapping" ]; then
        forwarded_host=${port_mapping%:*}
        forwarded_host=${forwarded_host#\[}
        forwarded_host=${forwarded_host%\]}
        forwarded_port=${port_mapping##*:}
    fi

    if [ -n "$container_ip" ]; then
        log "Container IP: $container_ip"
    elif [[ $private_docker != true ]]; then
        warn "Could not retrieve container IP address; fallback to SSH via forwarded host port"
    fi

    if [ -n "$forwarded_port" ]; then
        # Normalize wildcard host addresses to loopback for local SSH command
        if [ "$forwarded_host" = "0.0.0.0" ] || [ "$forwarded_host" = "::" ] || [ -z "$forwarded_host" ]; then
            ssh_target_host="127.0.0.1"
        else
            ssh_target_host="$forwarded_host"
        fi

        log "SSH endpoint: ${forwarded_host:-0.0.0.0}:$forwarded_port"
        log "SSH command: ssh -p $forwarded_port $container_user_name@$ssh_target_host"
    fi
}

# Function to stop and remove container
stop_container() {
    lookup_container
    if [[ -z $current_id ]]; then warn "No such environment: $container_name"; return; fi
    "${engine[@]}" rm -fv "$current_id"
}

manage_environment() {
    require_container
    case $action in
        snapshot)
            warn "Snapshots exclude /home/$container_user_name and its workspace. Review system files for credentials before sharing."
            "${engine[@]}" commit \
                --change 'ENV DEV_SSH_LISTEN=' \
                --change 'ENV HOST_PERMS=' \
                --change 'ENV DEV_ASCEND=' \
                --change 'ENV DEV_CANN=' \
                --change 'ENV ASCEND_RT_VISIBLE_DEVICES=' \
                --change 'ENV ASCEND_VISIBLE_DEVICES=' \
                --change 'LABEL devcontainer.ssh=""' \
                --change 'LABEL devcontainer.project=""' \
                --change 'LABEL devcontainer.owner=""' \
                --change 'LABEL devcontainer.workspace=""' \
                --change 'LABEL devcontainer.environment=""' \
                --change 'LABEL devcontainer.source=""' \
                "$current_id" "$target" ;;
        halt) "${engine[@]}" stop "$current_id" ;;
        start|restart) "${engine[@]}" "$action" "$current_id"; query_ip ;;
    esac
}

validate_config() {
    [[ -n ${OS_CONFIGS[$os_version]:-} ]] || die "Invalid OS version: $os_version"
    [[ $build_mode == slim || $build_mode == minimal || $build_mode == full ]] || die "Invalid build mode: $build_mode"
}

# Use image metadata, never the source host's username or workspace path.
use_portable_image() {
    local metadata source_os source_mode
    resolved_id=$("${engine[@]}" image inspect --format "$image_id_format" "$1")
    metadata=$("${engine[@]}" image inspect --format \
        '{{index .Config.Labels "devcontainer.os"}} {{index .Config.Labels "devcontainer.mode"}}' "$resolved_id")
    read -r source_os source_mode <<< "$metadata"
    [[ -n $source_os && -n $source_mode ]] || die "Missing dev-container labels. Rebuild the source image with this setup.sh."
    [[ -z $requested_os || $requested_os == "$source_os" ]] || die "Image OS is $source_os"
    [[ -z $requested_mode || $requested_mode == "$source_mode" ]] || die "Image mode is $source_mode"
    os_version=$source_os
    build_mode=$source_mode
    validate_config
    environment_identity
    image_name=$1
}

# A tag can be reused by another build. Never silently export a different image.
resolve_export() {
    local tagged_id
    if [[ -n $env_name && -z $image_override ]]; then
        require_container
        source_id=$("${engine[@]}" container inspect --format '{{.Image}}' "$current_id")
        image_name=$("${engine[@]}" container inspect --format '{{index .Config.Labels "devcontainer.source"}}' "$current_id")
        if [[ -z $image_name || $image_name == '<no value>' ]]; then
            image_name=$("${engine[@]}" container inspect --format '{{.Config.Image}}' "$current_id")
        fi
        [[ -n $image_name && $image_name != -* ]] || die "Specify --image REF"
        tagged_id=$("${engine[@]}" image inspect --format "$image_id_format" "$image_name") || die "Missing original tag. Specify --image REF"
        [[ -n $source_id && ${source_id#sha256:} == "${tagged_id#sha256:}" ]] || die "Source tag changed. Specify --image REF explicitly"
        warn "Exporting the base image '$image_name' (excludes container writable-layer changes). Run --snapshot REF first to include them."
    fi
    log "Source image: $image_name"
}

export_image() {
    local source_id=""
    resolve_export
    if [[ $action == save ]]; then
        save_image "$target"
    else
        if [[ $image_name != "$target" ]]; then "${engine[@]}" tag "${source_id:-$image_name}" "$target"; fi
        "${engine[@]}" push "$target"
    fi
}

save_image() {
    local file=$1 tmp ref=$image_name
    # Docker saves every tag in a repository if the tag is omitted.
    if [[ ${ref##*/} != *:* ]]; then ref+=:latest; fi
    # Never truncate an existing archive, even if saving fails halfway through.
    [[ ! -e $file && ! -L $file ]] || die "Archive already exists: $file"
    tmp=$(mktemp -- "$file.XXXXXX")
    if "${engine[@]}" save "$ref" > "$tmp" && ln -T -- "$tmp" "$file"; then
        rm -- "$tmp"
        log "Saved $ref to $file"
    else
        rm -- "$tmp"
        die "Could not save $file. Choose a new writable path."
    fi
}

load_image() {
    local output ref
    output=$("${engine[@]}" load -i "$1")
    printf '%s\n' "$output"
    ref=$(tr -d '\r' <<< "$output" | sed -n 's/^Loaded image: //p')
    if [[ -z $ref ]] && grep -q '^Loaded image ID: ' <<< "$output"; then
        die "Loaded an untagged image ID archive. Export with a repository:tag via --save."
    fi
    [[ -n $ref && $ref != *$'\n'* && $ref != -* ]] || die "Expected a single tagged image from --save"
    use_portable_image "$ref"
}

set_action() {
    [[ -z $action ]] || die "Choose only one action (see --help)"
    action=$1
    target=${2:-}
}

import_image() {
    prepare_devices
    if [[ $action == pull ]]; then
        "${engine[@]}" pull "$target"
        use_portable_image "$target"
    else
        load_image "$target"
    fi
}

action=""
requested_os=""
requested_mode=""
while (($#)); do
    case "$1" in
        -h|--help) show_usage; exit 0 ;;
        -l|--list) list_os_versions; exit 0 ;;
        -b|--build) set_action build ;;
        -r|--run) set_action run ;;
        -s|--stop) set_action stop ;;
        -i|--ip) set_action ip ;;
        -c|--config) set_action config ;;
        --version) echo "V$version"; exit 0 ;;
        --replace) replace=true ;;
        --check-cann|--check-ascend|--check-ascend-root|--check-ascend-user|--doctor|--install-cli|--components|--repair-tools) set_action "${1#--}" ;;
        --check-network) check_network=true ;;
        --strict-tools) strict_tools=true ;;
        --dry-run) dry_run=true ;;
        --list-envs|--list-images|--disk-usage|--clean-cache|--start|--halt|--restart|--shell|--logs)
            set_action "${1#--}" ;;
        --privileged) privileged=true ;;
        --no-privileged) privileged=false ;;
        --init-storage|--show-storage|--reset-storage|--daemon-stop) set_action "${1#--}" ;;
        --engine)
            set_action engine
            shift
            [[ $# -gt 0 && $1 != -* ]] || die "Expected --engine COMMAND [ARGS...]"
            break ;;
        -o|--os|-m|--mode|-p|--container-runtime|-w|--workspace-dir|-a|--ssh-bind-address|-P|--ssh-host-port|\
        --name|--gpu|--ascend|--ascend-runtime|--cann|--device|--storage|--storage-dir|--storage-driver|--ssh-key|--add-ssh-key|--ssh-loginuid|--base-image|--region|--image|--snapshot|--save|--load|--push|--pull)
            [[ -n ${2:-} && $2 != -* ]] || die "Missing value for $1"
            case "$1" in
                -o|--os) requested_os=$2; os_version=$2 ;;
                -m|--mode) requested_mode=$2; build_mode=$2 ;;
                -p|--container-runtime) container_runtime=$2 ;;
                -w|--workspace-dir) workspace_dir=$2 ;;
                -a|--ssh-bind-address) ssh_bind_address=$2 ;;
                -P|--ssh-host-port) ssh_host_port=$2; port_requested=true ;;
                --name) env_name=$2 ;;
                --gpu) gpu=$2 ;;
                --ascend) ascend=$2 ;;
                --ascend-runtime) ascend_runtime=$2 ;;
                --cann) cann=$2 ;;
                --device) devices+=("$2") ;;
                --storage) storage=$2 ;;
                --storage-dir) storage_dir=$2 ;;
                --storage-driver)
                    case "$2" in
                        auto|overlay2|fuse-overlayfs|vfs) storage_driver=$2 ;;
                        *) die "Invalid Docker storage driver: $2" ;;
                    esac ;;
                --ssh-key) ssh_key=$2 ;;
                --ssh-loginuid) ssh_loginuid=$2; loginuid_requested=true ;;
                --region) region=$2 ;;
                --base-image) base_override=$2 ;;
                --image) image_override=$2 ;;
                *) set_action "${1#--}" "$2" ;;
            esac
            shift ;;
        *) die "Unknown option: $1 (see --help)" ;;
    esac
    shift
done

action=${action:-build}
if [[ -n $ssh_key ]]; then
    case $action in
        build|run|pull|load|config) ;;
        *) die "--ssh-key applies at creation. Use --add-ssh-key FILE for an existing environment." ;;
    esac
fi
[[ $ssh_loginuid == auto || $ssh_loginuid == strict ]] || die "Invalid --ssh-loginuid mode"
if [[ ${loginuid_requested:-} == true ]]; then
    case $action in
        build|run|pull|load|config) ;;
        *) die "--ssh-loginuid applies when creating a container" ;;
    esac
fi
if [[ -n $env_name ]]; then
    [[ $env_name =~ ^[a-z0-9][a-z0-9_-]{0,62}$ && $env_name != homes ]] || die "Invalid environment name"
    if [[ -z ${port_requested:-} ]]; then ssh_host_port=0; fi
fi
[[ $ascend_runtime =~ ^(auto|native|manual)$ ]] || die "Invalid Ascend runtime"
[[ $cann =~ ^(auto|host|none)$ ]] || die "Invalid CANN mode"
if [[ $ascend == none && $ascend_runtime != auto ]]; then
    die "Select devices with --ascend first"
fi
[[ $ascend =~ ^(none|auto|all|[0-9]+(,[0-9]+)*)$ ]] || die "Invalid Ascend selector"
[[ $strict_tools == false || ( $action == build && $build_mode == full ) ]] || die "--strict-tools requires a full build"
[[ $check_network == false || $action == doctor ]] || die "--check-network requires --doctor"
[[ $gpu =~ ^(none|auto|all|[0-9]+(,[0-9]+)*)$ ]] || die "Invalid GPU selector"
[[ $dry_run == false || $action == clean-cache ]] || die "--dry-run requires --clean-cache"
[[ $action != clean-cache || $storage == project ]] || die "No cleanup on system storage"
validate_config
[[ $region == auto || $region == cn || $region == global ]] || die "Invalid region: $region"
[[ $ssh_host_port =~ ^[0-9]{1,5}$ ]] && ((10#$ssh_host_port <= 65535)) || die "SSH port must be 0..65535"
ssh_host_port=$((10#$ssh_host_port))
if [[ $ssh_bind_address =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    for octet in ${ssh_bind_address//./ }; do
        ((10#$octet <= 255)) || die "Invalid SSH bind address"
    done
elif [[ $ssh_bind_address == *:* ]] && valid_ipv6 "$ssh_bind_address"; then
    ssh_bind_address="[$ssh_bind_address]"
else
    die "Expected an IPv4 or IPv6 SSH bind address"
fi
if [[ -n $image_override && $action != run && $action != save && $action != push ]]; then
    die "--image requires --run, --save or --push"
fi
[[ $workspace_dir != *:* ]] || die "Workspace path cannot contain ':'"
workspace_dir=$(realpath -m -- "$workspace_dir")
read -r base_image distro_name distro_version distro_codename <<< "${OS_CONFIGS[$os_version]}"
base_image=${base_override:-$base_image}
image_name=${image_override:-dev_${os_version}_${build_mode}_${host_user_name}}
if [[ -n $env_name && -z $image_override ]]; then image_name+="-$env_name"; fi
environment_identity
resolve_storage_defaults
if [[ -z $container_runtime ]]; then
    if command -v podman >/dev/null; then container_runtime=podman; else container_runtime=docker; fi
fi
[[ $container_runtime == docker || $container_runtime == podman ]] || die "Invalid runtime: $container_runtime"
[[ $storage == project || $storage == system ]] || die "Invalid storage: $storage"
storage_dir=$(realpath -m -- "$storage_dir")
[[ $storage_dir != *:* && $storage_dir != / ]] || die "Invalid storage directory"
image_id_format='{{.Id}}'
if [[ $container_runtime == podman ]]; then image_id_format='{{.ID}}'; fi
runtime_paths
if [[ -n $storage_driver && $private_docker != true ]]; then
    die "--storage-driver requires -p docker --storage project"
fi
storage_driver=${storage_driver:-auto}
if [[ $action == show-storage ]]; then show_storage; exit 0; fi
if [[ $action == init-storage ]]; then save_storage_defaults; exit 0; fi
# Never change credentials or device settings during ordinary management.
case $action in
    build|run|pull|load|config)
        resolve_device_defaults
        if [[ $privileged == true && $action != config ]]; then
            warn "Privileged container enabled. Use trusted images only. Device selection does not isolate host devices. Disable with --no-privileged."
        fi
        case $ssh_key in
            none) ssh_key="" ;;
            "") ssh_key=auto; resolve_public_key optional ;;
            *) resolve_public_key ;;
        esac
        ;;
    add-ssh-key) ssh_key=$target; resolve_public_key ;;
esac
if [[ $action == config ]]; then show_config; exit 0; fi
if [[ $action == daemon-stop && $private_docker != true ]]; then die "--daemon-stop requires -p docker --storage project"; fi
if [[ $action == doctor ]]; then
    doctor https://registry.hub.docker.com/ https://github.com/ https://repo.anaconda.com/miniconda/
    exit 0
fi
if [[ $action == install-cli ]]; then
    mkdir -p "$HOME/.local/bin"
    dest="$HOME/.local/bin/dc"
    [[ $(readlink "$dest" || true) == "$project_dir/scripts/dc" ]] || ln -sT "$project_dir/scripts/dc" "$dest"
    log "Installed $dest. Add ~/.local/bin to PATH and remove any older dc shell function."
    exit 0
fi
prepare_runtime
if [[ $action == daemon-stop ]]; then exit 0; fi
if [[ $action == engine ]]; then exec "${engine[@]}" "$@"; fi

case $action in
    list-envs) list_environments; refresh_environment_log; exit 0 ;;
    list-images) "${engine[@]}" images --filter "label=devcontainer.project=$project_id" --filter "label=devcontainer.owner=$host_user_id"; exit 0 ;;
    disk-usage) disk_usage; exit 0 ;;
    clean-cache) clean_cache; exit 0 ;;
    add-ssh-key) with_environment_lock add_ssh_key; exit 0 ;;
    snapshot) with_environment_lock manage_environment; exit 0 ;;
    start|halt|restart) with_environment_lock manage_environment; refresh_environment_log; exit 0 ;;
    check-cann|check-ascend|check-ascend-root|check-ascend-user)
        require_container
        check_user=$container_user_name
        check_action=check-ascend
        case $action in
            check-cann) check_action=check-cann ;;
            check-ascend|check-ascend-root) check_user=0 ;;
        esac
        "${engine[@]}" exec -i -u "$check_user" "$current_id" timeout 90 bash -ec \
            "$(<"$project_dir/scripts/container/check-ascend.sh")" "$check_action" < "$project_dir/tests/ascend-add.cpp"
        exit 0 ;;
    shell|logs|components|repair-tools)
        require_container
        case $action in
            components|repair-tools)
                mode=$("${engine[@]}" inspect -f '{{index .Config.Labels "build_mode"}}' "$current_id")
                "${engine[@]}" exec -u "$container_user_name" "$current_id" dev-components "$mode" "$action" ;;
            shell) "${engine[@]}" exec -it -u "$container_user_name" "$current_id" bash -l ;;
            logs) "${engine[@]}" logs --tail 200 "$current_id" ;;
        esac
        exit 0 ;;
    build) show_config ;;
    run) if [[ -n $image_override ]]; then use_portable_image "$image_name"; fi ;;
    pull|load) if [[ -z $env_name ]]; then import_image; fi ;;
    save|push) with_environment_lock export_image; exit 0 ;;
    ip) query_ip; refresh_environment_log; exit 0 ;;
    stop) with_environment_lock stop_container; refresh_environment_log; exit 0 ;;
esac
with_environment_lock run_container
refresh_environment_log
