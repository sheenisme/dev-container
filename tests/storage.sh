#!/bin/bash
# All engine actions in this suite go to a recording function.
set -eu
cd "$(dirname "$0")/.."
source scripts/storage.sh
source scripts/runtime.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
runtime_dir=$tmp
data_root="$tmp/data"
project_id=example
storage=project
container_runtime=docker
dry_run=false
die() { echo "$*" >&2; exit 1; }
log() { echo "$*"; }
record() {
    echo "$*" >> "$tmp/actions"
    if [[ $1 == info ]]; then echo "${REPORTED_ROOT:-$data_root}"; fi
}
engine=(record)
reject_cleanup() {
    if (clean_cache) >/dev/null 2>&1; then exit 1; fi
}
: > "$tmp/actions"
mkdir "$data_root"
claim_cache_scope
reject_cleanup
[[ ! -f $runtime_dir/cache-owner ]]
rmdir "$data_root"
claim_cache_scope
project_id=other reject_cleanup
storage=system reject_cleanup
REPORTED_ROOT=/var/lib/docker reject_cleanup
dry_run=true clean_cache > "$tmp/out"
grep -q 'Preview only' "$tmp/out"
if grep -q prune "$tmp/actions"; then exit 1; fi
clean_cache >/dev/null
grep -Fxq 'builder prune --force --filter until=24h' "$tmp/actions"
container_runtime=podman clean_cache >/dev/null
grep -Fxq 'image prune --force --filter label=devcontainer.project=example --filter until=24h' "$tmp/actions"
[[ $(grep -c prune "$tmp/actions") == 2 ]]
network_storage nfs
network_storage LeoFS
network_storage fuse.leofs
if network_storage xfs; then exit 1; fi
echo 'Cache scope tests passed'
