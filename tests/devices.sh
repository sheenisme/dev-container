#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
source scripts/devices.sh
source scripts/gpu.sh
die() { echo "$*" >&2; exit 1; }
log() { :; }
gpu=none
devices=()
ascend=none
prepare_devices
[[ ${#device_args[@]} == 0 ]]
ascend_inventory() { printf '0\n2\n'; }
device_node() { [[ $1 != "${missing:-}" ]]; }
# Provide the driver path through a test predicate.
ascend_driver_available() { return 0; }
ascend=2
prepare_devices
[[ ${device_args[*]} == *'/dev/davinci2 '* && ${device_args[*]} != *'/dev/davinci0 '* ]]
for path in davinci_manager devmm_svm hisi_hdc; do
    [[ ${device_args[*]} == *"/dev/$path"* ]]
done
ascend=all
prepare_devices
[[ ${device_args[*]} == *'/dev/davinci0 '* && ${device_args[*]} == *'/dev/davinci2 '* ]]
if (missing=/dev/hisi_hdc prepare_devices) 2>/dev/null; then exit 1; fi
if (ascend=1 prepare_devices) 2>/dev/null; then exit 1; fi
ascend=none
container_runtime=podman
gpu=auto
nvidia-ctk() { printf 'nvidia.com/gpu=0\nnvidia.com/gpu=3\n'; }
prepare_devices
[[ ${device_args[*]} == '--device nvidia.com/gpu=0 --device nvidia.com/gpu=3' ]]
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
./setup.sh --doctor --storage-dir "$tmp/unused" -P 0 >"$tmp/report" 2>&1
[[ ! -e $tmp/unused ]]
grep -q 'Ascend IDs' "$tmp/report"
HOME=$tmp scripts/container/components.sh full | grep -q 'Miniconda: unavailable'
if HOME=$tmp scripts/container/components.sh full strict >/dev/null; then exit 1; fi
echo 'Device, doctor and component tests passed'

printf '#!/bin/sh\necho "device used -8020"\nexit 1\n' > "$tmp/npu-smi"
chmod +x "$tmp/npu-smi"
DEV_ASCEND=1 PATH="$tmp:$PATH" scripts/container/components.sh slim > "$tmp/out"
grep -Fq 'devices mounted but busy (-8020)' "$tmp/out"
