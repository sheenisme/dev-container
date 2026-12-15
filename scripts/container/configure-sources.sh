#!/bin/bash
set -eu

# Keep each attempt independent so a partial update cannot mix two mirrors.
if [[ $DISTRO_NAME == ubuntu ]]; then
    state=/usr/local/share/dev-container
    mkdir -p "$state"
    files=(/etc/apt/sources.list)
    if [[ -f /etc/apt/sources.list.d/ubuntu.sources ]]; then
        files+=(/etc/apt/sources.list.d/ubuntu.sources)
    fi
    # Always switch from the original URLs, even when retrying after a CN build.
    for file in "${files[@]}"; do
        if [[ ! -f $state/${file##*/} ]]; then cp "$file" "$state/${file##*/}"; fi
    done
    printf '%s\n' 'Acquire::Retries "3";' 'Acquire::http::Timeout "30";' > /etc/apt/apt.conf.d/80dev-container
    for region in "$@"; do
        for file in "${files[@]}"; do
            cp "$state/${file##*/}" "$file"
            if [[ $region == cn ]]; then
                sed -Ei 's@(archive|security|ports)\.ubuntu\.com@mirrors.tuna.tsinghua.edu.cn@g' "$file"
            fi
        done
        if apt-get -o APT::Update::Error-Mode=any update && apt-get install -y apt-utils ca-certificates; then
            echo "$region" > "$state/apt-region"
            exit 0
        fi
        echo "APT mirror failed ($region)" >&2
        rm -rf /var/lib/apt/lists/*
    done
else
    # CentOS 7 and Stream 8 have both moved to the vault.
    if [[ $DISTRO_VERSION == 7 ]]; then
        release=7.9.2009
        path='centos/\$releasever'
    else
        release=8-stream
        path='\$contentdir/\$stream'
    fi
    for file in /etc/yum.repos.d/CentOS-*.repo; do cp "$file" "$file.orig"; done
    for region in "$@"; do
        vault=https://vault.centos.org
        if [[ $region == cn ]]; then vault=https://mirrors.tuna.tsinghua.edu.cn/centos-vault; fi
        for file in /etc/yum.repos.d/CentOS-*.repo; do
            sed -e 's/^mirrorlist=/#mirrorlist=/' \
                -e "s|^#baseurl=http://mirror.centos.org/$path|baseurl=$vault/$release|" "$file.orig" > "$file"
        done
        if yum --setopt=retries=2 makecache && yum install -y ca-certificates; then
            rm /etc/yum.repos.d/CentOS-*.repo.orig
            exit 0
        fi
        yum clean all
    done
fi
echo "No working package repository" >&2
exit 1
