#!/bin/bash
set -eu

if [[ ${DEV_ASCEND:-} == 1 || ${DEV_CANN:-} == 1 ]]; then
    printf '%s\n' /usr/local/Ascend/driver/lib64{,/driver,/common} /usr/local/dcmi > /etc/ld.so.conf.d/dev-ascend.conf
    if [[ ${DEV_CANN:-} == 1 ]]; then
        echo /usr/local/Ascend/ascend-toolkit/latest/lib64 >> /etc/ld.so.conf.d/dev-ascend.conf
        # Login shells do not inherit sshd's environment. Never edit the mounted home.
        cat > /etc/profile.d/dev-cann.sh <<'PROFILE'
if [ -r /usr/local/Ascend/ascend-toolkit/set_env.sh ]; then
    . /usr/local/Ascend/ascend-toolkit/set_env.sh
fi
PROFILE
        for rc in /etc/zsh/zprofile /etc/zprofile; do
            if [[ -f $rc ]] && ! grep -Fq '/etc/profile.d/dev-cann.sh' "$rc"; then
                printf '\n. /etc/profile.d/dev-cann.sh\n' >> "$rc"
            fi
        done
    fi
    ldconfig -X
fi

user=${DEV_USER:-sheen}
home=/home/$user
IFS=: read -r uid gid <<< "${HOST_PERMS:-1000:1000}"
[[ $uid =~ ^[0-9]+$ && $gid =~ ^[0-9]+$ ]] || { echo "Invalid HOST_PERMS" >&2; exit 1; }
if [[ $uid == 0 ]]; then uid=1000; gid=1000; fi
old_uid=$(id -u "$user")
old_gid=$(id -g "$user")

if [[ $old_uid != "$uid" || $old_gid != "$gid" ]]; then
    if [[ $old_uid != "$uid" ]] && getent passwd "$uid" >/dev/null; then
        echo "Cannot map $user to UID $uid, already in use in the image" >&2
        exit 1
    fi
    if ! getent group "$gid" >/dev/null; then
        groupmod -g "$gid" "$user"
    fi
    # usermod -u would recursively change ownership of the bind-mounted workspace.
    usermod -d /nonexistent-dev-container-home "$user"
    usermod -u "$uid" -g "$gid" "$user"
    usermod -d "$home" "$user"
    # setup.sh owns the bind-mounted home. Never recursively chown host files.
    if ! grep -Fq " $home " /proc/self/mountinfo; then
        find "$home" -path "$home/workspace" -prune -o -uid "$old_uid" -exec chown -h "$uid:$gid" {} +
    fi
fi

# The anonymous volume keeps the host identity across restarts and out of snapshots.
key=/var/lib/dev-container/ssh/ssh_host_ed25519_key
mkdir -p /run/sshd /var/lib/dev-container/ssh
if [[ ! -s $key ]]; then ssh-keygen -q -t ed25519 -N '' -f "$key"; fi
# A read-only bind may have a host UID that is neither root nor the mapped
# user. Keep StrictModes enabled and store the copy in the SSH volume only.
authorized_keys=.ssh/authorized_keys
if [[ -f /run/dev-container.pub ]]; then
    public_key=/var/lib/dev-container/ssh/authorized_keys
    install -o "$uid" -g "$gid" -m 600 /run/dev-container.pub "$public_key"
    authorized_keys+=" $public_key"
fi
# There is no systemd-user-sessions service to finish boot in this container.
# Leave any administrator-provided /etc/nologin policy in place.
rm -f /run/nologin
# Only probe the SSH session module inside our container, before accepting logins.
if [[ $$ == 1 && -f /usr/local/bin/dev-container-loginuid.py ]]; then
    /usr/bin/python3 -I /usr/local/bin/dev-container-loginuid.py "$user" "$uid" "${DEV_SSH_LOGINUID:-auto}"
fi
# Bash 4.2 (CentOS 7) treats empty arrays as unset under nounset.
set --
if [[ -n ${DEV_SSH_LISTEN:-} ]]; then
    set -- -o "ListenAddress=$DEV_SSH_LISTEN"
fi
exec /usr/sbin/sshd -D -e -h "$key" "$@" -o "AllowUsers=$user" -o PermitRootLogin=no \
    -o "AuthorizedKeysFile=$authorized_keys"
