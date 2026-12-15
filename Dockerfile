# setup.sh checks local images and pulls before FROM, including mirror.gcr.io
# and m.daocloud.io/docker.io. Direct builds may pass any trusted BASE_IMAGE.
ARG BASE_IMAGE=docker.io/library/ubuntu:22.04
FROM ${BASE_IMAGE}

ARG USER_NAME=sheen
ARG BUILD_MODE=full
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

# Install Oh My Zsh and plugins (only in full mode with zsh)
RUN if [ "${BUILD_MODE}" = "full" ] && command -v zsh >/dev/null 2>&1; then \
    echo '# Basic zsh configuration\n\
bindkey -e\n\
autoload -Uz compinit\n\
compinit\n\
setopt autocd\n\
setopt extendedglob\n\
setopt prompt_subst\n\
\n\
# Basic prompt\n\
if [[ ! -f ~/.oh-my-zsh/oh-my-zsh.sh ]]; then\n\
  PS1="%F{green}%n@%m:%F{blue}%~%f $ "\n\
  echo "Oh My Zsh not installed. To install manually run:"\n\
  echo "sh -c \"\$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)\""\n\
fi\n\
\n\
# History settings\n\
HISTFILE=~/.zsh_history\n\
HISTSIZE=10000\n\
SAVEHIST=10000\n\
setopt appendhistory\n\
' > /home/${USER_NAME}/.zshrc_basic && \
    set +e && \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended; zsh_exit=$?; \
    if [ $zsh_exit -eq 0 ]; then \
      echo "Oh My Zsh installed successfully"; \
      git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions || true; \
      git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting || true; \
      if [ -f ~/.zshrc ]; then \
        sed -i 's/plugins=(git)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/' ~/.zshrc || true; \
        echo 'export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#a0a0a0"' >> ~/.zshrc; \
        echo 'ZSH_DISABLE_COMPFIX="true"' >> ~/.zshrc; \
        echo 'DISABLE_AUTO_UPDATE="true"' >> ~/.zshrc; \
        echo 'ZSH_THEME="robbyrussell"' >> ~/.zshrc; \
      fi; \
    else \
      echo "Oh My Zsh installation failed - using basic zsh configuration"; \
      cp /home/${USER_NAME}/.zshrc_basic /home/${USER_NAME}/.zshrc; \
    fi; \
    set -e; \
fi

# Install Miniconda (only in full mode)
RUN if [ "${BUILD_MODE}" = "full" ]; then \
    global=https://repo.anaconda.com/miniconda; cn=https://mirrors.tuna.tsinghua.edu.cn/anaconda/miniconda; \
    case "$SOURCE_REGION" in cn) sources="$cn $global";; global) sources="$global";; *) sources="$global $cn";; esac; \
    for source in $sources; do \
        if curl -fsSL --retry 2 --connect-timeout 15 "$source/Miniconda3-latest-Linux-$(uname -m).sh" -o miniconda.sh && \
            bash miniconda.sh -b -p "$HOME/miniconda3"; then \
            echo 'export PATH="$HOME/miniconda3/bin:$PATH"' >> ~/.zshrc; \
            "$HOME/miniconda3/bin/conda" init zsh || true; \
            break; \
        fi; \
    done; \
    rm -f miniconda.sh; \
    test -x "$HOME/miniconda3/bin/conda" || echo "Warning: Miniconda installation failed" >&2; \
fi

# Add terminal customizations (only in full mode with zsh)
RUN if [ "${BUILD_MODE}" = "full" ] && command -v zsh >/dev/null 2>&1 && [ -f ~/.zshrc ]; then \
    echo '\n# Custom terminal settings' >> ~/.zshrc && \
    echo 'export TERM="xterm-256color"' >> ~/.zshrc && \
    echo 'export LANG="en_US.UTF-8"' >> ~/.zshrc && \
    echo '\n# Installation helper functions' >> ~/.zshrc && \
    echo 'function install_omz() {' >> ~/.zshrc && \
    echo '  echo "Installing Oh My Zsh..."' >> ~/.zshrc && \
    echo '  sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"' >> ~/.zshrc && \
    echo '}' >> ~/.zshrc && \
    echo 'function install_zsh_plugins() {' >> ~/.zshrc && \
    echo '  echo "Installing zsh plugins..."' >> ~/.zshrc && \
    echo '  git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions' >> ~/.zshrc && \
    echo '  git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting' >> ~/.zshrc && \
    echo '  sed -i '\''s/plugins=(git)/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/'\'' ~/.zshrc' >> ~/.zshrc && \
    echo '  echo "Please restart your shell to apply changes"' >> ~/.zshrc && \
    echo '}' >> ~/.zshrc; \
fi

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

COPY scripts/container/entrypoint.sh /usr/local/bin/dev-container-entrypoint
VOLUME ["/var/lib/dev-container/ssh"]
EXPOSE 22
CMD ["/usr/local/bin/dev-container-entrypoint"]
