# setup.sh checks local images and pulls before FROM, including mirror.gcr.io
# and m.daocloud.io/docker.io. Direct builds may pass any trusted BASE_IMAGE.
ARG BASE_IMAGE=docker.io/library/ubuntu:22.04
FROM ${BASE_IMAGE}

ARG USER_NAME=sheen
ARG SOURCE_REGION=auto
ENV DEV_USER=${USER_NAME}

# Environment variables for distribution information
ARG DISTRO_NAME=ubuntu
ARG DISTRO_VERSION=22.04
ARG DISTRO_CODENAME=jammy
RUN test -n "${DISTRO_VERSION}" || { echo "DISTRO_VERSION not set"; exit 1; } && \
    test -n "${DISTRO_CODENAME}" || { echo "DISTRO_CODENAME not set"; exit 1; }
ENV container=oci
ENV distro=${DISTRO_NAME}${DISTRO_VERSION}
ENV distro_codename=${DISTRO_CODENAME}
ENV DEBIAN_FRONTEND=noninteractive

# Oregon (OR), USA — Pacific time
ENV TZ=America/Los_Angeles
COPY scripts/container/configure-sources.sh /usr/local/bin/configure-sources
RUN case "$SOURCE_REGION" in \
        auto) configure-sources global cn ;; \
        cn) configure-sources cn global ;; \
        global) configure-sources global ;; \
        *) echo 'Invalid SOURCE_REGION' >&2; exit 1 ;; \
    esac

# Only changes to the selected distribution invalidate these package layers.
COPY scripts/container/${DISTRO_NAME}-packages.sh /usr/local/bin/${DISTRO_NAME}-packages
ARG BUILD_MODE=full
RUN "${DISTRO_NAME}-packages" essential && rm -f /etc/ssh/ssh_host_*
RUN "${DISTRO_NAME}-packages" shell
RUN "${DISTRO_NAME}-packages" tools
RUN "${DISTRO_NAME}-packages" development
RUN "${DISTRO_NAME}-packages" python

# US conventions with UTF-8 in both non-interactive and SSH sessions.
RUN if [ "$DISTRO_NAME" = ubuntu ]; then \
        locale-gen en_US.UTF-8 zh_CN.UTF-8 && update-locale LANG=en_US.UTF-8; \
    else \
        printf 'LANG=en_US.UTF-8\n' > /etc/locale.conf; \
    fi && \
    test -e "/usr/share/zoneinfo/$TZ" && \
    ln -snf "/usr/share/zoneinfo/$TZ" /etc/localtime && echo "$TZ" > /etc/timezone && \
    echo 'LANG=en_US.UTF-8' >> /etc/environment
ENV LANG=en_US.UTF-8

# Ubuntu 24.04 pre-allocates UID/GID 1000. Map host IDs only when starting.
RUN set -e; \
    if [ "$(id -u ubuntu 2>/dev/null)" = 1000 ]; then userdel -r ubuntu; fi; \
    shell=/bin/bash; if [ "$BUILD_MODE" = full ]; then shell=$(command -v zsh); fi; \
    groupadd -g 1000 "$USER_NAME"; \
    useradd -m -u 1000 -g 1000 -s "$shell" "$USER_NAME"; \
    if [ "$DISTRO_NAME" = ubuntu ]; then usermod -aG sudo "$USER_NAME"; \
    else usermod -aG wheel "$USER_NAME"; fi

# Minimal images skip LLVM. Clean up after the last package transaction.
ENV LLVM_VERSION=18
RUN "${DISTRO_NAME}-packages" llvm && "${DISTRO_NAME}-packages" clean

# Configure user environment
USER ${USER_NAME}
WORKDIR /home/${USER_NAME}

# Create .ssh directory for the user
RUN mkdir -p /home/${USER_NAME}/.ssh && \
    chmod 700 /home/${USER_NAME}/.ssh && \
    touch /home/${USER_NAME}/.ssh/authorized_keys && \
    chmod 600 /home/${USER_NAME}/.ssh/authorized_keys

# Create scripts directory and copy scripts
RUN mkdir -p /home/${USER_NAME}/scripts
COPY --chown=1000:1000 ./scripts/set_proxy.sh /home/${USER_NAME}/scripts/
RUN chmod +x /home/${USER_NAME}/scripts/*.sh

# The login shell is ready before attempting any optional downloads.
COPY scripts/container/install-zsh-extras.sh /usr/local/bin/install-zsh-extras
COPY scripts/container/zshrc /usr/local/share/dev-container/zshrc
RUN if [ "$BUILD_MODE" = full ]; then \
        cp /usr/local/share/dev-container/zshrc ~/.zshrc_basic && \
        cp ~/.zshrc_basic ~/.zshrc && install-zsh-extras; \
    fi

COPY scripts/container/install-conda.sh /usr/local/bin/install-conda
RUN if [ "$BUILD_MODE" = full ]; then \
        install-conda || { rc=$?; [ "$rc" = 75 ] || exit "$rc"; }; \
    fi

COPY scripts/container/components.sh /usr/local/bin/dev-components
ARG STRICT_TOOLS=false
RUN if [ "$STRICT_TOOLS" = true ]; then dev-components "$BUILD_MODE" strict; fi

# Switch back to root for final configuration
USER root

# Create workspace directory if it doesn't exist
RUN mkdir -p /home/${USER_NAME}/workspace && \
    chown ${USER_NAME}:${USER_NAME} /home/${USER_NAME}/workspace

# Copy shell config to /etc/skel for SSH sessions (only if exists)
RUN if [ -f /home/${USER_NAME}/.zshrc ]; then \
    cp /home/${USER_NAME}/.zshrc /etc/skel/.zshrc && \
    chown root:root /etc/skel/.zshrc; \
elif [ -f /home/${USER_NAME}/.bashrc ]; then \
    cp /home/${USER_NAME}/.bashrc /etc/skel/.bashrc && \
    chown root:root /etc/skel/.bashrc; \
fi

COPY scripts/container/ssh-loginuid.py /usr/local/bin/dev-container-loginuid.py
COPY scripts/container/entrypoint.sh /usr/local/bin/dev-container-entrypoint
VOLUME ["/var/lib/dev-container/ssh"]
EXPOSE 22
CMD ["/usr/local/bin/dev-container-entrypoint"]
