# Shared by the offline configuration preview and container creation.
device_node() { [[ -c $1 || -b $1 ]]; }

ascend_inventory() {
    local path
    for path in /dev/davinci[0-9]*; do
        if [[ $path =~ ^/dev/davinci[0-9]+$ ]] && device_node "$path"; then
            printf '%s\n' "${path#/dev/davinci}"
        fi
    done | sort -n
}

ascend_driver_available() { [[ -d /usr/local/Ascend/driver/lib64 ]]; }

cann_available() {
    local root=${cann_toolkit_root:-/usr/local/Ascend/ascend-toolkit}
    [[ -r $root/set_env.sh && -r $root/latest/include/acl/acl.h && -r $root/latest/lib64/libascendcl.so ]]
}

# Resolve the host inventory once, before any build. GPU runtime support
# still has to be checked against the selected engine after it starts.
resolve_device_defaults() {
    local cards="" path
    if [[ $ascend == auto ]]; then
        cards=$(ascend_inventory | paste -sd, -)
        if [[ -n $cards && $ascend_runtime != native ]]; then
            for path in /dev/davinci_manager /dev/devmm_svm /dev/hisi_hdc; do
                if ! device_node "$path"; then
                    warn "Skipping automatic Ascend setup: missing $path"
                    cards=""
                    break
                fi
            done
            if [[ -n $cards ]] && ! ascend_driver_available; then
                warn "Skipping automatic Ascend setup: missing driver libraries"
                cards=""
            fi
        fi
        ascend=${cards:-none}
    fi
    if [[ $cann == auto ]]; then
        if cann_available; then cann=host; else cann=none; fi
    fi
}

cann_args() {
    local root=${cann_toolkit_root:-/usr/local/Ascend/ascend-toolkit}
    [[ ${cann:-auto} != none ]] || return 0
    if ! cann_available; then
        [[ ${cann:-auto} != host ]] || die "Missing CANN development toolkit at $root"
        warn "Host CANN toolkit unavailable. Using the image's own environment."
        return 0
    fi
    # For compile-only environments the linker may still need libascend_hal.
    if [[ ${1:-} == compile ]] && ascend_driver_available; then
        run_args+=(-v /usr/local/Ascend/driver/lib64:/usr/local/Ascend/driver/lib64:ro)
    fi
    # latest may link inside ascend-toolkit (relative) or outside (e.g. /usr/local/Ascend/cann -> cann-9.2.1).
    local -a mounts=("$root")
    local cursor next real seen m
    for cursor in "$root/latest" "$root/set_env.sh"; do
        [[ -e $cursor || -L $cursor ]] || continue
        local depth=0
        while [[ -L $cursor && $depth -lt 16 ]]; do
            next=$(readlink -- "$cursor" || true)
            [[ -n $next ]] || break
            if [[ $next != /* ]]; then next=$(realpath -m -- "$(dirname -- "$cursor")/$next"); fi
            if [[ $next != "$root" && $next != "$root/"* && -e $next ]]; then
                seen=false
                for m in "${mounts[@]}"; do [[ $next == "$m" || $next == "$m/"* ]] && seen=true && break; done
                [[ $seen == true ]] || mounts+=("$next")
            fi
            cursor=$next
            depth=$((depth + 1))
        done
        real=$(realpath -e -- "$cursor" 2>/dev/null || true)
        if [[ -n $real && $real != "$root" && $real != "$root/"* ]]; then
            seen=false
            for m in "${mounts[@]}"; do [[ $real == "$m" || $real == "$m/"* ]] && seen=true && break; done
            [[ $seen == true ]] || mounts+=("$real")
        fi
    done
    for m in "${mounts[@]}"; do run_args+=(-v "$m:$m:ro"); done
    run_args+=(-e DEV_CANN=1
        -e "ASCEND_TOOLKIT_HOME=$root/latest" -e "ASCEND_HOME_PATH=$root/latest"
        -e "ASCEND_OPP_PATH=$root/latest/opp" -e "ASCEND_AICPU_PATH=$root/latest")
    log "CANN: read-only host toolkit ${mounts[*]}"
}

ascend_args() {
    local id inventory runtimes="" backend=${ascend_runtime:-auto}
    local -a cards
    if [[ $ascend == none ]]; then
        if [[ ${cann:-auto} == host ]]; then cann_args compile; fi
        return 0
    fi
    inventory=$(ascend_inventory)
    if [[ $ascend == all || $ascend == auto ]]; then
        if [[ -z $inventory ]]; then
            if [[ $ascend == auto ]]; then
                if [[ ${cann:-auto} == host ]]; then cann_args compile; fi
                return 0
            fi
            die "No Ascend /dev/davinciN devices found"
        fi
        mapfile -t cards <<< "$inventory"
    else
        IFS=, read -ra cards <<< "$ascend"
    fi
    for id in "${cards[@]}"; do
        grep -Fxq "$id" <<< "$inventory" || die "Missing Ascend device /dev/davinci$id"
    done
    if [[ ${container_runtime:-} == docker && ${privileged:-false} == true ]]; then
        if [[ $backend == auto ]]; then backend=manual; fi
    fi
    if [[ ${container_runtime:-} == docker && $backend != manual && " ${run_args[*]} " != *" --runtime=nvidia "* ]]; then
        runtimes=$("${engine[@]}" info --format '{{range $k,$v := .Runtimes}}{{$k}} {{end}}' 2>/dev/null || true)
    fi
    if [[ " $runtimes " == *" ascend "* ]]; then
        local csv
        csv=$(IFS=,; echo "${cards[*]}")
        run_args+=(--runtime=ascend -e "ASCEND_VISIBLE_DEVICES=$csv")
        log "Ascend Docker Runtime: $csv"
    elif [[ $backend == native ]]; then
        die "Need Docker with the ascend runtime. Restart an idle project daemon after installation, or select --ascend-runtime manual."
    else
        log "Ascend manual passthrough: ${cards[*]}"
        ascend_manual "${cards[@]}"
    fi
    run_args+=(-e DEV_ASCEND=1)
    cann_args
}

ascend_manual() {
    local path id
    local expose_all=false csv
    if [[ ${container_runtime:-} == docker && ${privileged:-false} == true ]]; then
        # Docker already supplies the device nodes. Select cards for CANN only.
        expose_all=true
        csv=$(IFS=,; echo "$*")
        run_args+=(-e "ASCEND_RT_VISIBLE_DEVICES=$csv")
    else
        for id in "$@"; do run_args+=(--device "/dev/davinci$id"); done
    fi
    for path in /dev/davinci_manager /dev/devmm_svm /dev/hisi_hdc; do
        device_node "$path" || die "Missing Ascend control device $path"
        if [[ $expose_all == false ]]; then run_args+=(--device "$path"); fi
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
