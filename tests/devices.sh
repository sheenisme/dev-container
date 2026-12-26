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
warn() { :; }
cann_available() { [[ ${toolkit:-no} == yes ]]; }
(
    container_runtime=docker
    ascend_runtime=auto
    ascend=auto cann=auto privileged=true toolkit=yes
    resolve_device_defaults
    [[ $ascend == 0,2 && $cann == host && $privileged == true ]]
    prepare_devices
    [[ ${device_args[*]} == *'ASCEND_RT_VISIBLE_DEVICES=0,2'* ]]
    ascend=auto cann=none privileged=false
    resolve_device_defaults
    [[ $ascend == 0,2 && $cann == none && $privileged == false ]]
    ascend=none privileged=true
    resolve_device_defaults
    [[ $privileged == true ]]
    ascend=auto privileged=true missing=/dev/hisi_hdc
    resolve_device_defaults
    [[ $ascend == none && $privileged == true ]]
    ascend_inventory() { :; }
    ascend=auto cann=auto privileged=true toolkit=no
    resolve_device_defaults
    [[ $ascend == none && $cann == none && $privileged == true ]]
    ascend=auto cann=auto privileged=true toolkit=yes
    resolve_device_defaults
    [[ $ascend == none && $cann == host && $privileged == true ]]
)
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
container_runtime=docker
runtime_info() { echo "${registered:-runc}"; }
engine=(runtime_info)
ascend=0,2
registered="runc ascend"
toolkit=yes
prepare_devices
[[ ${device_args[*]} == *"--runtime=ascend -e ASCEND_VISIBLE_DEVICES=0,2"* ]]
[[ ${device_args[*]} != *"--device "* && ${device_args[*]} != *"--privileged"* ]]
[[ ${device_args[*]} == *"/usr/local/Ascend/ascend-toolkit:/usr/local/Ascend/ascend-toolkit:ro"* ]]
privileged=true
prepare_devices
[[ ${device_args[*]} == *'ASCEND_RT_VISIBLE_DEVICES=0,2'* ]]
[[ ${device_args[*]} == *'DEV_CANN=1'* && ${device_args[*]} != *'--device '* && ${device_args[*]} != *'--runtime='* ]]
./setup.sh -p docker --ascend 0 --cann host -c | grep -F 'Privileged container: true'
./setup.sh -p docker --cann host --privileged -c >/dev/null
privileged=false
ascend_runtime=manual
cann=none
prepare_devices
[[ ${device_args[*]} == *'/dev/davinci0 '* && ${device_args[*]} != *'DEV_CANN='* ]]
ascend_runtime=native
registered=runc
if (prepare_devices) 2>/dev/null; then exit 1; fi
ascend_runtime=auto
prepare_devices
[[ ${device_args[*]} == *'/dev/davinci2 '* ]]
ascend=none
cann=host
prepare_devices
[[ ${device_args[*]} == *'DEV_CANN=1'* && ${device_args[*]} != *'--device'* ]]
[[ ${device_args[*]} == *'driver/lib64:ro'* && ${device_args[*]} != *'--runtime='* ]]
if (toolkit=no prepare_devices) 2>/dev/null; then exit 1; fi
cann=none
for option in '--ascend-runtime bogus' '--cann unknown'; do
    if ./setup.sh -c $option >/dev/null 2>&1; then exit 1; fi
done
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


printf '#!/bin/sh\necho "device used -8020"\nexit 1\n' > "$tmp/npu-smi"
chmod +x "$tmp/npu-smi"
DEV_ASCEND=1 PATH="$tmp:$PATH" scripts/container/components.sh slim > "$tmp/out"
grep -Fq 'npu-smi failed for ' "$tmp/out"

# Exercise both check actions without requiring a driver or hardware in CI.
cat > "$tmp/g++" <<'CC'
#!/bin/bash
grep -q aclnnAdd check.cpp || exit 1
printf '#!/bin/bash\necho executed > "$HOME/ran"\nexit 17\n' > check
chmod +x check
CC
chmod +x "$tmp/g++"
check_action() {
    HOME=$tmp PATH="$tmp:$PATH" ASCEND_TOOLKIT_HOME=$tmp bash -ec "$(cat scripts/container/check-ascend.sh)" "$1" < tests/ascend-add.cpp
}
check_action check-cann
[[ ! -f $tmp/ran ]]
if check_action check-ascend; then exit 1; fi
[[ -f $tmp/ran ]]

# Verify cann_args resolves cross-directory absolute symlinks (e.g. ascend-toolkit/latest -> /usr/local/Ascend/cann -> cann-9.2.1).
(
    fake_root="$tmp/ascend-toolkit"
    fake_real="$tmp/cann-9.2.1"
    fake_link="$tmp/cann"
    mkdir -p "$fake_root" "$fake_real/include/acl" "$fake_real/lib64"
    ln -s "$fake_real" "$fake_link"
    ln -s "$fake_link" "$fake_root/latest"
    ln -s "$fake_root/latest/set_env.sh" "$fake_root/set_env.sh"
    : > "$fake_real/set_env.sh"
    cann_toolkit_root="$fake_root" cann=host run_args=()
    cann_toolkit_root="$fake_root" cann=host cann_args
    [[ " ${run_args[*]} " == *"-v $fake_root:$fake_root:ro"* ]]
    [[ " ${run_args[*]} " == *"-v $fake_link:$fake_link:ro"* ]]
    [[ " ${run_args[*]} " == *"-v $fake_real:$fake_real:ro"* ]]
)
# Verify ascend_inventory / resolve_device_defaults keeps 10+ cards numerically sorted (CANN 9.2.1 fails with 207004 otherwise).
(
    sorted_ids=$(printf '%s\n' 0 1 10 11 2 9 | sort -n | paste -sd, -)
    [[ $sorted_ids == 0,1,2,9,10,11 ]]
    ascend_inventory() { printf '%s\n' 0 1 10 11 2 9 | sort -n; }
    container_runtime=docker ascend_runtime=auto privileged=true ascend=auto cann=none
    resolve_device_defaults
    [[ $ascend == 0,1,2,9,10,11 ]]
    prepare_devices
    [[ ${device_args[*]} == *'ASCEND_RT_VISIBLE_DEVICES=0,1,2,9,10,11'* ]]
)
echo 'Device, doctor and component tests passed'
