#!/bin/bash
# Offline CLI regression tests with a recording runtime.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export XDG_RUNTIME_DIR=$tmp/run
export HOME=$tmp PATH=$tmp:$PATH TRACE=$tmp/trace
export CONTAINER_RUNTIME=invalid WORKSPACE_DIR=/ignored SSH_HOST_PORT=9 SSH_BIND_ADDRESS=0.0.0.0
export NEW_ID=$(printf '%064d' 1) OLD_ID=$(printf '%064d' 2)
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
    start|restart|create|commit|stop|rm)
        for fd in /proc/$$/fd/*; do
            if [[ $(readlink "$fd") == */environment-*.lock ]]; then
                echo "Runtime inherited environment lock" >&2
                exit 42
            fi
        done ;;
esac
case "$1" in
    build)
        [[ $2 == --iidfile ]] || exit 2
        echo "$NEW_ID" > "$3" ;;
    image)
        if [[ $3 == --format && $4 == '{{.I'[dD]'}}' ]]; then
            echo "${TAG_ID:-$NEW_ID}"
        elif [[ $3 == --format ]]; then
            echo "ubuntu2404 full"
        elif [[ $3 == */library/* && $3 != "${CACHE:-}" ]]; then
            exit 1
        fi ;;
    pull) [[ $2 == "${SUCCESS:-m.daocloud.io/docker.io/library/ubuntu:24.04}" ]] ;;
    info) if [[ ${NVIDIA:-} == yes ]]; then echo '{"nvidia":{}}'; fi ;;
    create)
        if [[ $2 != --cap-add=* ]]; then echo seed-container; exit; fi
        for arg in "$@"; do
            case $arg in
                devcontainer.project=*) project=${arg#*=} ;;
                devcontainer.owner=*) owner=${arg#*=} ;;
                devcontainer.workspace=*) workspace=${arg#*=} ;;
                --name=*) name=${arg#*=} ;;
            esac
        done
        [[ ${FAIL_CREATE:-} != 1 ]] || exit 1
        echo "$project $owner $workspace $name" > "$HOME/identity"
        echo "$NEW_ID $name" > "$HOME/candidate"
        echo "$NEW_ID" ;;
    container)
        case $4 in
            *devcontainer.source*) echo original:full ;;
            '{{.Image}}') echo "$NEW_ID" ;;
            *) cat "$HOME/identity" ;;
        esac ;;
    start) [[ ${FAIL_START:-} != 2 || $2 != "$NEW_ID" ]] ;;
    rm) if [[ $3 == "$NEW_ID" ]]; then rm -f "$HOME/candidate"; fi ;;
    cp)
        echo default > "$3/.bashrc"
        [[ ${FAIL_COPY:-} != 1 ]] || exit 1
        mkdir "$3/.ssh" "$3/miniconda3"
        touch "$3/.ssh/authorized_keys" ;;
    ps)
        if [[ $2 == -aq ]]; then
            if [[ -n ${LOG_IDS:-} ]]; then echo "$LOG_IDS"; fi
            exit 0
        fi
        if [[ -f $HOME/candidate ]]; then
            cat "$HOME/candidate"
            rm -f "$HOME/candidate"
        elif [[ -n ${EXISTING:-} ]]; then
            echo "$OLD_ID $EXISTING"
        fi ;;
    port) echo '127.0.0.1:33222' ;;
    exec) [[ ${FAIL_START:-} != 1 ]] ;;
    logs) echo "entrypoint failed" ;;
    inspect)
        if [[ $3 == *State.Status* ]]; then
            if [[ $4 == "$OLD_ID" ]]; then
                echo '/tools|exited|ubuntu2204|slim|tools:v1|'
            else
                echo '/research|running|ubuntu2404|full|research:v2|'
            fi
        elif [[ $3 == *State.Running* ]]; then
            if [[ ${FAIL_START:-} == 1 || ${STOPPED:-} == 1 ]]; then echo false; else echo true; fi
        else echo 10.0.0.1; fi ;;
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
system_setup --ssh-bind-address ::1 -c > "$TRACE"
has 'SSH bind address: [::1]'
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
reject -a :::
reject -a 2001:db8:::1
reject -a 1:2:3:4:5:6:7:8::
reject -p invalid
reject --workspace-dir
reject --push foo -r
reject -o invalid
reject -m invalid
reject -p docker --region invalid
reject -p docker --ssh-loginuid invalid
reject -p docker --ssh-loginuid auto --start
: > "$TRACE"
system_setup --container-runtime docker --workspace-dir "$tmp/one dir" --ssh-host-port 0 \
    --ssh-bind-address 127.0.0.2 -o ubuntu2404 > /dev/null
has 'docker pull docker.io/library/ubuntu:24.04'
has 'docker pull mirror.gcr.io/library/ubuntu:24.04'
has 'BASE_IMAGE=m.daocloud.io/docker.io/library/ubuntu:24.04'
has 'SOURCE_REGION=auto'
has '-p 127.0.0.2::22'
has 'HOST_PERMS=1042:1042'
has 'DEV_SSH_LOGINUID=auto'
absent '--userns'
has "$tmp/one dir/dev_ubuntu2404_full_sheen:/home/sheen/workspace"
absent 'USER_PASSWD'
absent 'HOST_USER_ID'
home="$tmp/one dir/homes/dev_ubuntu2404_full_sheen"
has "$home:/home/sheen"
has 'docker cp seed-container:/home/sheen/.'
has "docker create $NEW_ID"
has 'docker rm -v seed-container'
[[ -d $home/miniconda3 && -f $home/.ssh/authorized_keys ]]
[[ $(stat -c %a "$home/.ssh") == 700 ]]
echo edited > "$home/.bashrc"
mkdir "$home/.vscode-server"
echo keep > "$home/.vscode-server/state"
: > "$TRACE"
system_setup -p docker -o ubuntu2404 -w "$tmp/one dir" --ssh-loginuid strict -r > /dev/null
has 'DEV_SSH_LOGINUID=strict'
absent 'docker pull'
absent 'docker build'
absent 'docker create dev_'
absent 'docker cp'
grep -qx edited "$home/.bashrc"
grep -qx keep "$home/.vscode-server/state"
: > "$TRACE"
HTTP_PROXY=http://10.6.212.42:2080 HTTPS_PROXY=http://10.6.212.42:2080 \
    NO_PROXY=localhost,127.0.0.1,::1 \
    system_setup -p docker -o ubuntu2404 -w "$tmp/proxy" -r > /dev/null
has '-e HTTP_PROXY=http://10.6.212.42:2080'
has '-e http_proxy=http://10.6.212.42:2080'
has '-e HTTPS_PROXY=http://10.6.212.42:2080'
has '-e https_proxy=http://10.6.212.42:2080'
has '-e NO_PROXY=localhost,127.0.0.1,::1'
has '-e no_proxy=localhost,127.0.0.1,::1'
: > "$TRACE"
FAIL_COPY=1 reject -p docker -o ubuntu2404 -w "$tmp/incomplete" -r
has 'docker rm -v seed-container'
absent 'docker create --cap-add'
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
EXISTING=dev_ubuntu2404_full_sheen system_setup -p docker -w "$tmp/two" -o ubuntu2404 --snapshot localhost/snapshot:v1 2>/dev/null
system_setup -p docker --image localhost/snapshot:v1 --save "$tmp/env.tar" > /dev/null
reject -p docker --save "$tmp/env.tar"
FAIL_SAVE=1 reject -p docker --save "$tmp/partial.tar"
[[ ! -e "$tmp/partial.tar" ]]
has "save dev_ubuntu2204_full_$(whoami):latest"
grep -qx archive "$tmp/env.tar"
system_setup -p docker --no-privileged --load "$tmp/env.tar" -w "$tmp/three" > /dev/null
system_setup -p docker --image localhost/snapshot:v1 --push registry.example.com/team/dev:v1
SUCCESS=registry.example.com/team/dev:v1 system_setup -p docker --no-privileged -w "$tmp/four" -P 2300 --pull registry.example.com/team/dev:v1 >/dev/null
has "docker commit --change ENV DEV_SSH_LISTEN="
has "$OLD_ID localhost/snapshot:v1"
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
absent 'docker create --cap-add'
: > "$TRACE"
ssh-keygen -q -t ed25519 -N '' -f "$tmp/key"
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
has "podman logs --tail 50 $NEW_ID"

# Only the verified full ID may be stopped, renamed or removed, even in CI.
: > "$TRACE"
export EXISTING=dev_ubuntu2404_full_sheen
managed=(-p docker -o ubuntu2404 -w "$tmp/five")
(
    exec 7>"$XDG_RUNTIME_DIR/dev-container-locks-1042/environment-$EXISTING.lock"
    flock -n 7
    reject "${managed[@]}" --replace -r
    reject "${managed[@]}" --halt
    absent 'docker stop'
)
CI=true reject "${managed[@]}" -r </dev/null
CI=true reject -p docker -o ubuntu2404 -w "$tmp/not-mine" --replace -r
reject -p docker -o ubuntu2404 -w "$tmp/not-mine" -s
absent 'docker stop'
absent 'docker rm'
absent 'docker rename'
FAIL_CREATE=1 reject "${managed[@]}" --replace -r
has "docker stop $OLD_ID"
has "docker rename $OLD_ID $EXISTING.rollback-"
has "docker rename $OLD_ID $EXISTING"
has "docker start $OLD_ID"
absent "docker rm -v $OLD_ID"
: > "$TRACE"
FAIL_START=2 reject "${managed[@]}" --replace -r
has "docker rm -fv $NEW_ID"
has "docker start $OLD_ID"
: > "$TRACE"
STOPPED=1 FAIL_START=2 reject "${managed[@]}" --replace -r
absent "docker start $OLD_ID"
: > "$TRACE"
LOG_IDS="$OLD_ID $NEW_ID" system_setup "${managed[@]}" --replace -r >/dev/null
report="$tmp/five/environments.log"
[[ $(stat -c %a "$report") == 600 ]]
grep -Fq '[research] running  ubuntu2404  full  research:v2' "$report"
grep -Fq 'ssh -p 33222 sheen@127.0.0.1' "$report"
grep -Fq 'docker exec -it -u 0 research passwd sheen' "$report"
grep -Fq 'docker start tools' "$report"
LOG_IDS="$NEW_ID" system_setup "${managed[@]}" --list-envs >/dev/null
[[ $(grep -Fc '[research]' "$report") == 1 ]]
if grep -Fq '[tools]' "$report"; then exit 1; fi
has "docker rm -v $OLD_ID"
absent "docker start $OLD_ID"
mkdir -p "$tmp/.ssh"
cp "$tmp/key.pub" "$tmp/.ssh/nonstandard name.pub"
: > "$TRACE"
system_setup "${managed[@]}" --add-ssh-key auto >/dev/null
has "docker exec -i -u sheen $OLD_ID /usr/bin/python3 -I -c"
absent 'docker build'
absent 'docker restart'
absent 'docker rm'
reject "${managed[@]}" --add-ssh-key "$tmp/key"
reject "${managed[@]}" --ssh-key auto --start
reject "${managed[@]}" -w "$tmp/wrong-home" --add-ssh-key auto
system_setup "${managed[@]}" --halt >/dev/null
system_setup "${managed[@]}" --restart >/dev/null
system_setup "${managed[@]}" -s >/dev/null
has "docker restart $OLD_ID"
has "docker rm -fv $OLD_ID"
system_setup -p docker -w "$tmp/five" --name "$EXISTING" --save "$tmp/named.tar" >/dev/null
has "docker save original:full"
TAG_ID=$OLD_ID reject -p docker -w "$tmp/five" --name "$EXISTING" --push repo/other:v2
: > "$TRACE"
reject "${managed[@]}" -b </dev/null
absent 'docker build'
for check in check-cann check-ascend-user check-ascend check-ascend-root; do
    : > "$TRACE"
    system_setup "${managed[@]}" "--$check" >/dev/null
    case $check in
        check-cann|check-ascend-user) expected=sheen ;;
        *) expected=0 ;;
    esac
    has "docker exec -i -u $expected $OLD_ID timeout 90 bash -ec"
    [[ $(grep -c '^docker exec ' "$TRACE") == 1 ]]
    if [[ $check == check-cann ]]; then has ' check-cann'; else has ' check-ascend'; fi
    absent ' check-ascend-root'
    absent ' check-ascend-user'
    absent '--privileged'
done
unset EXISTING
reject -p docker --name '../foo' -c
reject -p docker --name homes -c
reject -p docker --gpu 0,x -c
reject -p docker --gpu all -b -w "$tmp/unavailable"
reject -p docker --device /dev/does-not-exist -b -w "$tmp/unavailable"
reject -p docker --ascend 99999 -b -w "$tmp/unavailable"
absent 'docker build'
[[ ! -d $tmp/unavailable ]]
system_setup -p docker --ascend none --cann none --gpu none --ssh-key none --device /dev/null --device /dev/zero -m slim -w "$tmp/slim" -r >/dev/null
has '--device /dev/null --device /dev/zero'
has ' --privileged '
absent '/run/dev-container.pub'
absent 'DEV_CANN=1'
: > "$TRACE"
NVIDIA=yes system_setup -p docker --ascend none --no-privileged -m slim -w "$tmp/slim" -r >/dev/null
has '--gpus all'
has "$tmp/.ssh/nonstandard name.pub:/run/dev-container.pub:ro"
absent '--privileged'
: > "$TRACE"
system_setup -p docker --privileged -m slim -w "$tmp/slim" -r >/dev/null
has ' --privileged '
./setup.sh --install-cli >/dev/null
(cd / && "$HOME/.local/bin/dc" --storage system ps)
has 'docker ps'
reject -p docker --gpu all -w "$tmp/gpu" -r
: > "$TRACE"
NVIDIA=yes system_setup -p docker --ascend none --gpu 0,2 --name gpu-train -w "$tmp/exp" -r >/dev/null
has '--name=gpu-train'
has ' --privileged '
has '-p 127.0.0.1::22'
has '--gpus "device=0,2"'
has "$tmp/exp/homes/gpu-train:/home/sheen"
system_setup -p docker -w "$tmp/exp" --list-envs >/dev/null
has '--filter label=devcontainer.owner=1042'
printf '#!/bin/bash\necho nvidia.com/gpu=1\necho nvidia.com/gpu=all\n' > "$tmp/nvidia-ctk"
chmod +x "$tmp/nvidia-ctk"
system_setup -p podman --gpu 1 -w "$tmp/cdi" -r >/dev/null
has '--device nvidia.com/gpu=1'
reject -p podman --gpu 3 -w "$tmp/cdi" -r
reject -p docker --clean-cache
reject -p podman --dry-run
# Check the default Podman path without a service, system storage or a remote connection.
export XDG_RUNTIME_DIR="$tmp/run" CONTAINER_HOST="ssh://unused"
: > "$TRACE"
./setup.sh -p podman --storage-dir "$tmp/storage" -w "$tmp/isolated" -o ubuntu2404 -r > /dev/null
has "podman --remote=false --root $tmp/storage/podman-"
has "--runroot $tmp/run/dev-container-"
has "--tmpdir $tmp/run/dev-container-"
has " create --cap-add"
./setup.sh -p podman --storage-dir "$tmp/storage" --clean-cache --dry-run >/dev/null
absent 'image prune'
./setup.sh -p podman --storage-dir "$tmp/storage" --clean-cache >/dev/null
has 'image prune --force --filter label=devcontainer.project='
absent 'system prune'
absent 'volume prune'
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
    source scripts/storage.sh
    project_id=test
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
