#!/bin/bash
# setup.sh supplies the C++ source on stdin and the requested action as $0.
set -e
printf 'Ascend check as %s (UID %s)\n' "$(id -un)" "$(id -u)"
root=/usr/local/Ascend/ascend-toolkit
if [[ -r $root/set_env.sh ]]; then source "$root/set_env.sh"; fi
: "${ASCEND_TOOLKIT_HOME:?Missing CANN. Recreate with --cann host}"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
cat > check.cpp
g++ -std=c++11 check.cpp -I"$ASCEND_TOOLKIT_HOME/include" -L"$ASCEND_TOOLKIT_HOME/lib64" \
    -lascendcl -lnnopbase -lopapi -o check
echo "CANN compile and link passed."
if [[ $0 == check-ascend ]]; then
    echo "Testing ACLNN Add on logical NPU 0."
    if ! ./check > output.log 2>&1; then
        cat output.log >&2
        if grep -Eq 'drv(Err|Ret)=87|device is used|-8020' output.log; then
            echo "Driver denied access or reported a busy device. Check allocation with --doctor." >&2
            if [[ $EUID != 0 ]]; then
                echo "A successful root npu-smi query does not verify access for $(id -un). Compare both users in the same container." >&2
            fi
        fi
        exit 1
    fi
    cat output.log
fi
