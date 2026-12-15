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
    inspect) echo 10.0.0.1 ;;
    save) echo archive; [[ ${FAIL_SAVE:-} != 1 ]] ;;
    load) echo "Loaded image: localhost/snapshot:v1" ;;
esac
RUNTIME
chmod +x "$tmp/docker"
ln -s docker "$tmp/podman"
printf '#!/bin/sh\necho 1042\n' > "$tmp/id"
chmod +x "$tmp/id"

reject() {
    if ./setup.sh "$@" > /dev/null 2>&1; then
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
has "Workspace root: $project/workspace"
has "Container home: $project/workspace/homes/dev_ubuntu2204_full_sheen -> /home/sheen"
has "Workspace: $project/workspace/dev_ubuntu2204_full_sheen -> /home/sheen/workspace"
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
./setup.sh --container-runtime docker --workspace-dir "$tmp/one dir" --ssh-host-port 0 \
    --ssh-bind-address 127.0.0.2 -o ubuntu2404 > /dev/null
has 'docker pull docker.io/library/ubuntu:24.04'
has 'docker pull mirror.gcr.io/library/ubuntu:24.04'
has 'BASE_IMAGE=m.daocloud.io/docker.io/library/ubuntu:24.04'
has 'SOURCE_REGION=auto'
has '-p 127.0.0.2::22'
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
./setup.sh -p docker -o ubuntu2404 -w "$tmp/one dir" -r > /dev/null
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
CACHE=mirror.gcr.io/library/ubuntu:24.04 ./setup.sh -p podman -o ubuntu2404 -w "$tmp/two" --region global > /dev/null
absent ' pull '
absent 'daocloud'
has '--pull=never'
has 'BASE_IMAGE=mirror.gcr.io/library/ubuntu:24.04'
: > "$TRACE"
./setup.sh -p docker -o ubuntu2404 -w "$tmp/two" --region cn > /dev/null
absent 'pull docker.io'
has 'SOURCE_REGION=cn'
: > "$TRACE"
reject -o ubuntu2404 -p docker --base-image private/library/missing
has 'pull private/library/missing'
absent 'docker build'
absent 'daocloud'
: > "$TRACE"
./setup.sh -p docker -o ubuntu2404 --snapshot localhost/snapshot:v1 2>/dev/null
./setup.sh -p docker --image localhost/snapshot:v1 --save "$tmp/env.tar" > /dev/null
reject -p docker --save "$tmp/env.tar"
FAIL_SAVE=1 reject -p docker --save "$tmp/partial.tar"
[[ ! -e "$tmp/partial.tar" ]]
has "save dev_ubuntu2204_full_$(whoami):latest"
grep -qx archive "$tmp/env.tar"
./setup.sh -p docker --load "$tmp/env.tar" -w "$tmp/three" > /dev/null
./setup.sh -p docker --image localhost/snapshot:v1 --push registry.example.com/team/dev:v1
SUCCESS=registry.example.com/team/dev:v1 ./setup.sh -p docker -w "$tmp/four" -P 2300 --pull registry.example.com/team/dev:v1 >/dev/null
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
./setup.sh -p podman --image localhost/snapshot:v1 -r -w "$tmp/five" -a ::1 -P 0 --ssh-key "$tmp/key.pub" > /dev/null
has "$tmp/key.pub:/run/dev-container.pub:ro"
has '-p [::1]::22'
has '--userns=keep-id'
has '--user 0:0'
has "$tmp/five/homes/dev_ubuntu2404_full_sheen:/home/sheen"
echo 'setup.sh tests passed'
