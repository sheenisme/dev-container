#!/bin/bash
# Exercise CLI configuration in isolation, without connecting to Docker or Podman.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" PATH="$tmp:$PATH"
ln -s /bin/false "$tmp/podman"
ln -s /bin/false "$tmp/docker"
# Simulate two machines with the same checkout and home.
export TEST_MACHINE=11111111111111111111111111111111
cat > "$tmp/cat" <<'MOCK'
#!/bin/bash
if [[ ${1:-} == /etc/machine-id ]]; then echo "$TEST_MACHINE"; else exec /bin/cat "$@"; fi
MOCK
chmod +x "$tmp/cat"
store="$tmp/local disk"
reject() {
    if "$@" > /dev/null 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
}
reject ./setup.sh --init-storage
reject ./scripts/dc -p podman storage-init "$store"
reject ./scripts/dc storage-init "$store" --storage-driver invalid
./scripts/dc storage-init "$store" --storage-driver overlay2
profile=("$XDG_CONFIG_HOME"/dev-container/*.conf)
[[ ${#profile[@]} == 1 && $(stat -c %a "${profile[0]}") == 600 ]]
[[ -z $(ls -A "$store") ]]
config=$(./setup.sh -c)
[[ $config == *"Container runtime: docker"* && $config == *"$store/docker-"* ]]
[[ $config == *"driver preference: overlay2"* ]]
preview=$(./scripts/dc storage)
[[ $preview == "$(./setup.sh --show-storage)" && $config == *"$preview"* ]]
[[ $(./setup.sh -p podman -c) == *"$PWD/.runtime/podman-"* ]]
[[ $(./setup.sh -p docker --storage system -c) != *"$store"* ]]
[[ $(./setup.sh --storage-driver auto -c) == *"driver preference: auto"* ]]
override=$(./setup.sh --storage-dir "$tmp/override" -c)
[[ $override == *"$tmp/override/docker-"* && $override == *"driver preference: auto"* ]]
[[ $(./setup.sh -c) == "$config" ]]
other=$(TEST_MACHINE=22222222222222222222222222222222 ./setup.sh -c)
[[ $other == *"Container runtime: podman"* && $other != *"$store"* ]]
[[ $(./scripts/dc -p podman storage) == *"$PWD/.runtime/podman-"* ]]
# Separate checkout on the same machine.
mkdir "$tmp/other"
cp setup.sh VERSION "$tmp/other/"
ln -s "$PWD/scripts" "$tmp/other/scripts"
[[ $("$tmp/other/setup.sh" -c) == *"Container runtime: podman"* ]]
# A missing mount must not silently create a new store.
mv "$store" "$tmp/moved"
reject ./scripts/dc storage
mv "$tmp/moved" "$store"
data=$(sed -n 's/^  Runtime data: //p' <<< "$config")
mkdir -p -m 700 "${data%/data}"
mkdir -p "$data/image/vfs"
reject ./scripts/dc storage-init "$store" --storage-driver overlay2
./setup.sh --init-storage --storage-dir "$store" --storage-driver vfs
[[ $(./scripts/dc storage) == *"driver preference: vfs"* ]]
printf '$(touch %s)\nauto\n' "$tmp/executed" > "${profile[0]}"
reject ./setup.sh -c
[[ ! -e $tmp/executed ]]
./scripts/dc storage-reset
[[ ! -e ${profile[0]} && -d $data/image/vfs ]]
[[ $(./setup.sh -c) == *"Container runtime: podman"* ]]
echo 'Storage defaults tests passed'
