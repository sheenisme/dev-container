# Use only the selected daemon. Podman needs CDI devices, not just a host binary.
gpu_args() {
    local available=false device inventory runtimes
    local -a ids
    [[ $gpu != none ]] || return 0
    if [[ $container_runtime == docker ]]; then
        runtimes=$("${engine[@]}" info --format '{{json .Runtimes}}' 2>/dev/null || true)
        if [[ $runtimes == *'"nvidia"'* ]]; then available=true; fi
    elif command -v nvidia-ctk >/dev/null; then
        inventory=$(nvidia-ctk cdi list 2>/dev/null || true)
        if grep -q '^nvidia.com/gpu=' <<< "$inventory"; then available=true; fi
    fi
    if [[ $available != true ]]; then
        [[ $gpu == auto ]] && return 0
        die "NVIDIA support unavailable in the selected $container_runtime. Check the NVIDIA runtime or Podman CDI devices."
    fi
    local selection=$gpu
    if [[ $selection == auto ]]; then selection=all; fi
    if [[ $container_runtime == docker ]]; then
        run_args+=(--runtime=nvidia)
        if [[ $selection == all ]]; then
            run_args+=(--gpus all)
        else
            run_args+=(--gpus "\"device=$selection\"")
        fi
    else
        if [[ $selection == all ]] && ! grep -Fxq 'nvidia.com/gpu=all' <<< "$inventory"; then
            selection=$(sed -n 's|^nvidia.com/gpu=\([0-9]*\)$|\1|p' <<< "$inventory" | paste -sd, -)
            [[ -n $selection ]] || die "No numeric NVIDIA CDI devices"
        fi
        IFS=, read -ra ids <<< "$selection"
        for device in "${ids[@]}"; do
            grep -Fxq "nvidia.com/gpu=$device" <<< "$inventory" || die "Missing NVIDIA CDI device $device"
            run_args+=(--device "nvidia.com/gpu=$device")
        done
    fi
    log "NVIDIA GPUs: $selection"
}
