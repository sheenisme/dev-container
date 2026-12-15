#!/bin/bash
# Offline CLI regression tests with a recording runtime.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp PATH=$tmp:$PATH TRACE=$tmp/trace
export CONTAINER_RUNTIME=invalid WORKSPACE_DIR=/ignored SSH_HOST_PORT=9 SSH_BIND_ADDRESS=0.0.0.0
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy
cat > "$tmp/docker" <<'RUNTIME'
#!/bin/bash
echo "${0##*/} $*" >> "$TRACE"
if [[ $1 == --host ]]; then
    [[ $2 == unix://*/docker.sock && -z ${DOCKER_CONTEXT:-} && -z ${DOCKER_HOST:-} ]] || exit 2
    shift 2
    if [[ $1 == info ]]; then echo "${WRONG_ROOT:-${TMPDIR%/*}/data}"; exit 0; fi
fi
if [[ $1 == --remote=false ]]; then
    [[ -z ${CONTAINER_HOST:-} && $2 == --root && $4 == --runroot && $6 == --tmpdir ]] || exit 2
    graph=$3
    shift 7
    if [[ $1 == info ]]; then echo "${WRONG_ROOT:-$graph}"; exit 0; fi
fi
case "$1" in
    image)
        if [[ $3 == --format ]]; then
            echo "ubuntu2404 full"
        elif [[ $3 == */library/* && $3 != "${CACHE:-}" ]]; then
            exit 1
        fi ;;
    pull) [[ $2 == "${SUCCESS:-m.daocloud.io/docker.io/library/ubuntu:24.04}" ]] ;;
    create) echo seed-container ;;
    cp)
        echo default > "$3/.bashrc"
        [[ ${FAIL_COPY:-} != 1 ]] || exit 1
        mkdir "$3/.ssh" "$3/miniconda3"
        touch "$3/.ssh/authorized_keys" ;;
    ps) if [[ $2 == --format ]]; then echo dev_ubuntu2404_full_sheen; fi ;;
    port) echo '127.0.0.1:33222' ;;
    exec) [[ ${FAIL_START:-} != 1 ]] ;;
    logs) echo "entrypoint failed" ;;
    inspect) echo 10.0.0.1 ;;
    save) echo archive; [[ ${FAIL_SAVE:-} != 1 ]] ;;
    load) echo "Loaded image: localhost/snapshot:v1" ;;
esac
RUNTIME
chmod +x "$tmp/docker"
ln -s docker "$tmp/podman"
printf '#!/bin/sh\necho 1042\n' > "$tmp/id"
chmod +x "$tmp/id"

system_setup() { ./setup.sh --storage system "$@"; }
reject() {
    if system_setup "$@" > /dev/null 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
}
has() { grep -Fq -- "$1" "$TRACE" || { cat "$TRACE"; exit 1; }; }
absent() { if grep -Fq -- "$1" "$TRACE"; then cat "$TRACE"; exit 1; fi; }

./setup.sh -c > "$TRACE"
has 'Container runtime: podman'
has 'SSH host port: 2222'
has 'SSH bind address: 127.0.0.1'
absent '/ignored'
project=$PWD
(cd "$tmp" && "$project/setup.sh" -p docker -c) > "$TRACE"
has "Storage: project"
has "Runtime data: $project/.runtime/docker-"
has "Docker storage driver preference: auto"
has "Workspace root: $project/workspace"
has "Container home: $project/workspace/homes/dev_ubuntu2204_full_sheen -> /home/sheen"
has "Workspace: $project/workspace/dev_ubuntu2204_full_sheen -> /home/sheen/workspace"
(cd "$tmp" && "$project/setup.sh" -p docker --storage-dir "custom storage" -c) > "$TRACE"
has "Runtime data: $tmp/custom storage/docker-"
has "Runtime temp: $tmp/custom storage/docker-"
has "Workspace root: $project/workspace"
absent "$project/.runtime/"
[[ ! -e "$tmp/custom storage" ]]
reject -P 65536
reject --ssh-host-port -1
reject -a 256.0.0.1
reject -p invalid
reject --workspace-dir
reject --push foo -r
reject -o invalid
reject -m invalid
reject -p docker --region invalid
: > "$TRACE"
system_setup --container-runtime docker --workspace-dir "$tmp/one dir" --ssh-host-port 0 \
    --ssh-bind-address 127.0.0.2 -o ubuntu2404 > /dev/null
has 'docker pull docker.io/library/ubuntu:24.04'
has 'docker pull mirror.gcr.io/library/ubuntu:24.04'
has 'BASE_IMAGE=m.daocloud.io/docker.io/library/ubuntu:24.04'
has 'SOURCE_REGION=auto'
has '-p 127.0.0.2::22'
has 'HOST_PERMS=1042:1042'
absent '--userns'
has "$tmp/one dir/dev_ubuntu2404_full_sheen:/home/sheen/workspace"
absent 'USER_PASSWD'
absent 'HOST_USER_ID'
home="$tmp/one dir/homes/dev_ubuntu2404_full_sheen"
has "$home:/home/sheen"
has 'docker cp seed-container:/home/sheen/.'
has 'docker rm -v seed-container'
[[ -d $home/miniconda3 && -f $home/.ssh/authorized_keys ]]
[[ $(stat -c %a "$home/.ssh") == 700 ]]
echo edited > "$home/.bashrc"
mkdir "$home/.vscode-server"
echo keep > "$home/.vscode-server/state"
: > "$TRACE"
system_setup -p docker -o ubuntu2404 -w "$tmp/one dir" -r > /dev/null
absent 'docker create'
absent 'docker cp'
grep -qx edited "$home/.bashrc"
grep -qx keep "$home/.vscode-server/state"
: > "$TRACE"
FAIL_COPY=1 reject -p docker -o ubuntu2404 -w "$tmp/incomplete" -r
has 'docker rm -v seed-container'
absent 'docker run'
[[ -z $(ls -A "$tmp/incomplete/homes") ]]
: > "$TRACE"
CACHE=mirror.gcr.io/library/ubuntu:24.04 system_setup -p podman -o ubuntu2404 -w "$tmp/two" --region global > /dev/null
absent ' pull '
absent 'daocloud'
has '--pull=never'
has 'BASE_IMAGE=mirror.gcr.io/library/ubuntu:24.04'
: > "$TRACE"
system_setup -p docker -o ubuntu2404 -w "$tmp/two" --region cn > /dev/null
absent 'pull docker.io'
has 'SOURCE_REGION=cn'
: > "$TRACE"
reject -o ubuntu2404 -p docker --base-image private/library/missing
has 'pull private/library/missing'
absent 'docker build'
absent 'daocloud'
: > "$TRACE"
system_setup -p docker -o ubuntu2404 --snapshot localhost/snapshot:v1 2>/dev/null
system_setup -p docker --image localhost/snapshot:v1 --save "$tmp/env.tar" > /dev/null
reject -p docker --save "$tmp/env.tar"
FAIL_SAVE=1 reject -p docker --save "$tmp/partial.tar"
[[ ! -e "$tmp/partial.tar" ]]
has "save dev_ubuntu2204_full_$(whoami):latest"
grep -qx archive "$tmp/env.tar"
system_setup -p docker --load "$tmp/env.tar" -w "$tmp/three" > /dev/null
system_setup -p docker --image localhost/snapshot:v1 --push registry.example.com/team/dev:v1
SUCCESS=registry.example.com/team/dev:v1 system_setup -p docker -w "$tmp/four" -P 2300 --pull registry.example.com/team/dev:v1 >/dev/null
has 'docker commit dev_ubuntu2404_full_sheen localhost/snapshot:v1'
has 'docker save localhost/snapshot:v1'
has "$tmp/three/dev_ubuntu2404_full_sheen:/home/sheen/workspace"
has "$tmp/three/homes/dev_ubuntu2404_full_sheen:/home/sheen"
has 'docker tag localhost/snapshot:v1 registry.example.com/team/dev:v1'
has 'docker push registry.example.com/team/dev:v1'
has 'docker pull registry.example.com/team/dev:v1'
has "$tmp/four/dev_ubuntu2404_full_sheen:/home/sheen/workspace"
has '-p 127.0.0.1:2300:22'
absent ' build '
absent '--privileged'
: > "$TRACE"
reject -p docker -o ubuntu2204 --load "$tmp/env.tar"
reject -p docker --pull registry.example.com/team/unreachable:v1
absent 'docker run'
: > "$TRACE"
echo 'ssh-ed25519 AAAAexample' > "$tmp/key.pub"
system_setup -p podman --image localhost/snapshot:v1 -r -w "$tmp/five" -a ::1 -P 0 --ssh-key "$tmp/key.pub" > /dev/null
has "$tmp/key.pub:/run/dev-container.pub:ro"
has '-p [::1]::22'
has '--userns=keep-id:uid=1000,gid=1000'
has 'HOST_PERMS=1000:1000'
absent 'HOST_PERMS=1042:1042'
has '--user 0:0'
has "$tmp/five/homes/dev_ubuntu2404_full_sheen:/home/sheen"
: > "$TRACE"
if FAIL_START=1 system_setup -p podman -o ubuntu2404 -w "$tmp/five" -r > "$tmp/start" 2>&1; then exit 1; fi
grep -qx 'entrypoint failed' "$tmp/start"
has 'podman logs --tail 50 dev_ubuntu2404_full_sheen'
# Check the default Podman path without a service, system storage or a remote connection.
export XDG_RUNTIME_DIR="$tmp/run" CONTAINER_HOST="ssh://unused"
: > "$TRACE"
./setup.sh -p podman --storage-dir "$tmp/storage" -w "$tmp/isolated" -o ubuntu2404 -r > /dev/null
has "podman --remote=false --root $tmp/storage/podman-"
has "--runroot $tmp/run/dev-container-"
has "--tmpdir $tmp/run/dev-container-"
has " run -d"
if grep '^podman ' "$TRACE" | grep -v ' --remote=false --root '; then exit 1; fi
: > "$TRACE"
if WRONG_ROOT=/var/lib/containers ./setup.sh -p podman --storage-dir "$tmp/storage" --engine ps >/dev/null 2>&1; then exit 1; fi
absent " ps"
if ./setup.sh -p docker --storage-dir "$tmp/storage" --engine ps >/dev/null 2>&1; then exit 1; fi
absent "docker "
reject -p docker --daemon-stop
reject --storage invalid
reject -p docker --storage-driver overlay2
if ./setup.sh -p podman --storage-driver vfs -c >/dev/null 2>&1; then exit 1; fi
if ./setup.sh -p docker --storage-driver invalid -c >/dev/null 2>&1; then exit 1; fi
./setup.sh -p docker --storage-driver vfs -c > "$TRACE"
has 'Docker storage driver preference: vfs'
# The Docker client must ignore the active context and target the project socket.
: > "$TRACE"
(
    source scripts/runtime.sh
    die() { echo "$*" >&2; exit 1; }
    export DOCKER_CONTEXT=shared DOCKER_HOST=unix:///run/docker.sock
    storage=project
    storage_driver=auto
    storage_dir="$tmp/storage"
    host_user_id=0
    container_runtime=docker
    action=engine
    runtime_paths
    run_dir="$tmp/docker-run"
    prepare_runtime
    "${engine[@]}" system df
)
has 'docker --host unix:///run/dev-container-'
has 'docker.sock system df'
absent 'docker.sock build'
echo 'setup.sh tests passed'
