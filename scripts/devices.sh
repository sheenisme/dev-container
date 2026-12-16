# Sourced by setup.sh. Keep passthrough opt-in and separate from privileged mode.
device_node() { [[ -c $1 || -b $1 ]]; }

ascend_inventory() {
    local path
    for path in /dev/davinci[0-9]*; do
        if [[ $path =~ ^/dev/davinci[0-9]+$ ]] && device_node "$path"; then
            printf '%s\n' "${path#/dev/davinci}"
        fi
    done
}

ascend_driver_available() { [[ -d /usr/local/Ascend/driver/lib64 ]]; }

ascend_args() {
    local id path inventory
    local -a cards
    [[ $ascend != none ]] || return 0
    inventory=$(ascend_inventory)
    if [[ $ascend == all || $ascend == auto ]]; then
        if [[ -z $inventory ]]; then
            [[ $ascend == auto ]] && return 0
            die "No Ascend /dev/davinciN devices found"
        fi
        mapfile -t cards <<< "$inventory"
    else
        IFS=, read -ra cards <<< "$ascend"
    fi
    for id in "${cards[@]}"; do
        grep -Fxq "$id" <<< "$inventory" || die "Missing Ascend device /dev/davinci$id"
        run_args+=(--device "/dev/davinci$id")
    done
    for path in /dev/davinci_manager /dev/devmm_svm /dev/hisi_hdc; do
        device_node "$path" || die "Missing Ascend control device $path"
        run_args+=(--device "$path")
    done
    ascend_driver_available || die "Ascend driver libraries not found"
    for path in /usr/local/Ascend/driver/{lib64,include,version.info} /usr/local/dcmi /etc/ascend_install.info; do
        if [[ -e $path ]]; then run_args+=(-v "$path:$path:ro"); fi
    done
    for path in /usr/local/bin/npu-smi /usr/local/sbin/npu-smi /usr/bin/npu-smi; do
        if [[ -x $path ]]; then
            run_args+=(-v "$path:/usr/local/bin/npu-smi:ro")
            break
        fi
    done
    run_args+=(-e DEV_ASCEND=1)
    log "Ascend devices: ${cards[*]}"
}

prepare_devices() {
    local path
    run_args=()
    gpu_args
    ascend_args
    for path in "${devices[@]}"; do
        [[ $path == /dev/* && $path != *:* && $(realpath -e -- "$path" 2>/dev/null) == /dev/* ]] &&
            device_node "$path" || die "Expected a local device node under /dev: $path"
        run_args+=(--device "$path")
    done
    device_args=("${run_args[@]}")
}
