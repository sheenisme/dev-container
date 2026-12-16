#!/bin/bash
# Exercise the real startup loop with fake clients. Never start a host daemon.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/runtime.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export PATH="$tmp:$PATH" TRACE="$tmp/attempts" READY="$tmp/ready"
runtime_dir="$tmp/project directory/.runtime/docker-test"
data_root=$runtime_dir/data
export EXPECTED_ROOT="$data_root"
run_dir=$tmp/run
docker_socket=$run_dir/docker.sock
engine=(docker --host "unix://$docker_socket")
storage_driver=auto
network_fs=false
export TMPDIR=$tmp
mkdir -p "$run_dir" "$data_root"
log() { echo "$*"; }
warn() { echo "$*" >&2; }
error() { echo "$*" >&2; }
die() { error "$*"; exit 1; }
fuse_available() { [[ ${NO_FUSE:-} != 1 ]]; }
sleep() { command sleep 0.05; }

cat > "$tmp/docker" <<'CLIENT'
#!/bin/bash
[[ $1 == --host && $2 == "unix://$TMPDIR/run/docker.sock" && $3 == info && -f $READY ]] || exit 1
cat "$READY"
CLIENT
cat > "$tmp/dockerd" <<'DAEMON'
#!/bin/bash
set -eu
for arg in "$@"; do
    case $arg in
        --add-runtime=ascend=*) echo "$arg" > "$TRACE.ascend" ;;
        --data-root=*) root=${arg#*=} ;;
        --storage-driver=*) driver=${arg#*=} ;;
    esac
done
[[ $root == "$EXPECTED_ROOT" ]]
echo "$driver" >> "$TRACE"
if [[ $driver == overlay2 && ${NATIVE_OK:-} != 1 ]]; then
    if [[ ${OTHER_FAILURE:-} == 1 ]]; then echo 'failed to start daemon: no space left on device'; exit 1; fi
    echo 'level=error msg="failed to mount overlay: invalid argument" storage-driver=overlay2'
    echo 'failed to start daemon: error initializing graphdriver: driver not supported: overlay2'
    exit 1
fi
if [[ $driver == fuse-overlayfs && ${FUSE_REJECTED:-} == 1 ]]; then
    echo 'failed to start daemon: error initializing graphdriver: driver not supported: fuse-overlayfs'
    exit 1
fi
if [[ $driver == vfs && ${VFS_REJECTED:-} == 1 ]]; then
    echo 'failed to start daemon: error initializing graphdriver: driver not supported: vfs'
    exit 1
fi
echo "$driver" > "$READY"
DAEMON
chmod +x "$tmp/docker" "$tmp/dockerd"

attempt() {
    : > "$TRACE"
    rm -f "$READY"
    start_project_docker > "$tmp/out" 2>&1
}

ascend_runtime_path() { echo /mock/ascend-docker-runtime; }
# Reproduce a failed overlay2 start on a filesystem not recognized as network storage.
attempt
grep -Fxq -- "--add-runtime=ascend=/mock/ascend-docker-runtime" "$TRACE.ascend"
[[ $(cat "$TRACE") == $'overlay2\nfuse-overlayfs' ]]
if storage_driver=vfs start_project_docker > "$tmp/out" 2>&1; then exit 1; fi
grep -q 'running with fuse-overlayfs' "$tmp/out"
# The old failure is still in dockerd.log. It must not cause another fallback.
if OTHER_FAILURE=1 attempt; then exit 1; fi
[[ $(cat "$TRACE") == overlay2 ]]
grep -q 'no space left on device' "$tmp/out"
NO_FUSE=1 attempt
grep -q '/dev/fuse' "$tmp/out"
grep -q 'copies each layer' "$tmp/out"
[[ $(cat "$TRACE") == $'overlay2\nvfs' ]]
network_fs=true NO_FUSE=1 attempt
[[ $(cat "$TRACE") == vfs ]]
FUSE_REJECTED=1 attempt
[[ $(cat "$TRACE") == $'overlay2\nfuse-overlayfs\nvfs' ]]
if NO_FUSE=1 VFS_REJECTED=1 attempt; then exit 1; fi
[[ $(cat "$TRACE") == $'overlay2\nvfs' ]]
if NO_FUSE=1 storage_driver=fuse-overlayfs attempt; then exit 1; fi
[[ ! -s $TRACE ]]
if storage_driver=overlay2 attempt; then exit 1; fi
[[ $(cat "$TRACE") == overlay2 ]]
NATIVE_OK=1 attempt
[[ $(cat "$TRACE") == overlay2 ]]
network_fs=true attempt
[[ $(cat "$TRACE") == fuse-overlayfs ]]
NO_FUSE=1 storage_driver=vfs attempt
[[ $(cat "$TRACE") == vfs ]]

# Restart a store initialized with a fallback driver. Never switch existing data.
mkdir -p "$data_root/image/fuse-overlayfs"
attempt
[[ $(cat "$TRACE") == fuse-overlayfs ]]
if NO_FUSE=1 attempt; then exit 1; fi
[[ ! -s $TRACE ]]
if storage_driver=vfs attempt; then exit 1; fi
[[ ! -s $TRACE ]]
mv "$data_root/image/fuse-overlayfs" "$data_root/image/vfs"
NATIVE_OK=1 attempt
[[ $(cat "$TRACE") == vfs ]]
mv "$data_root/image/vfs" "$data_root/image/overlay2"
if attempt; then exit 1; fi
[[ $(cat "$TRACE") == overlay2 ]]
mkdir "$data_root/image/vfs"
if attempt; then exit 1; fi
[[ ! -s $TRACE ]]
echo 'Project Docker storage tests passed'
