#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/ssh-keys.sh
log() { :; }
die() { echo "$*" >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/client"
mkdir -p "$HOME/.ssh" "$tmp/home"
ssh-keygen -q -t rsa -b 2048 -N '' -f "$tmp/first"
ssh-keygen -q -t ed25519 -N '' -f "$tmp/second"
cp "$tmp/first.pub" "$tmp/any file"
ssh_key="$tmp/any file"
resolve_public_key
first=$public_key
tr ' ' '\t' < "$tmp/first.pub" > "$tmp/tab-separated"
read_public_key "$tmp/tab-separated"
[[ $public_key == "$first" ]]
./setup.sh -c > "$tmp/config"
grep -Fq 'SSH public key mount: none' "$tmp/config"
ssh_key=auto
if (resolve_public_key) 2>/dev/null; then exit 1; fi
cp "$tmp/second.pub" "$HOME/.ssh/custom ssh.pub"
./setup.sh -c > "$tmp/config"
grep -Fq "SSH public key mount: $HOME/.ssh/custom ssh.pub" "$tmp/config"
resolve_public_key
[[ $ssh_key == "$HOME/.ssh/custom ssh.pub" ]]
cp "$tmp/first.pub" "$HOME/.ssh/another.pub"
if (ssh_key=auto; resolve_public_key) </dev/null 2>/dev/null; then exit 1; fi
./setup.sh -c </dev/null > "$tmp/config"
grep -Fq 'SSH public key mount: multiple keys found' "$tmp/config"
./scripts/dc storage </dev/null > "$tmp/storage" 2>&1
grep -Fq 'Docker storage driver preference:' "$tmp/storage"
if grep -Eq 'SSH|[.]pub' "$tmp/storage"; then exit 1; fi
./setup.sh --ssh-key none -c > "$tmp/config"
grep -Fq 'SSH public key mount: none' "$tmp/config"
./setup.sh --ssh-key "$tmp/any file" -c > "$tmp/config"
grep -Fq "SSH public key mount: $tmp/any file" "$tmp/config"
cat "$tmp/first.pub" "$tmp/second.pub" > "$tmp/multiple"
echo 'ssh-ed25519 AAAAinvalid' > "$tmp/bad"
for file in first multiple bad; do
    if read_public_key "$tmp/$file"; then exit 1; fi
done
install_key() {
    printf '%s\n' "$1" | python3 -I -c "$(cat scripts/container/add-ssh-key.py)" "$tmp/home"
}
auth=$tmp/home/.ssh/authorized_keys
install_key "$first"
[[ $(stat -c %a "$auth") == 600 && $(stat -c %a "$tmp/home/.ssh") == 700 ]]
printf '%s original' "$first" > "$auth"
read_public_key "$tmp/second.pub"
install_key "$public_key"
install_key "$public_key"
[[ $(cat "$auth") == "$first original"$'\n'"$public_key" ]]
printf 'restrict %s\n' "$first" > "$auth"
if install_key "$first" 2>/dev/null; then exit 1; fi
[[ $(cat "$auth") == "restrict $first" ]]
mv "$auth" "$tmp/outside"
ln -s "$tmp/outside" "$auth"
if install_key "$public_key" 2>/dev/null; then exit 1; fi
[[ $(cat "$tmp/outside") == "restrict $first" ]]
echo 'SSH key tests passed'
