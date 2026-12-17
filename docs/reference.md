# Configuration and tools

[Home](../README.md) · [Documentation](README.md) · [中文](reference.zh-CN.md)

## Build Modes

- **slim** provides SSH, Git, GCC/G++, CMake, Make and system Python for lightweight builds.
- **minimal** keeps extra libraries, Python development tools and distribution-specific utilities with Bash.
- **full** is the default. It adds Zsh and attempts LLVM, Miniconda, Oh My Zsh and plugin installation. Availability depends on downloads and the existing home.

## Supported OS Versions

| OS Version | Base Image | Description |
|------------|------------|-------------|
| `ubuntu2004` | Ubuntu 20.04 | Focal Fossa (LTS) |
| `ubuntu2204` | Ubuntu 22.04 | Jammy Jellyfish (LTS) - **Default** |
| `ubuntu2404` | Ubuntu 24.04 | Noble Numbat (LTS) |
| `centos7` | CentOS 7 | CentOS 7 |
| `centos8` | CentOS Stream 8 | CentOS Stream 8 |

## Script Options

You can use the following options with `setup.sh`:

| Option | Description                                 |
|--------|---------------------------------------------|
| `--name NAME` | Name an environment and allocate a free SSH port by default |
| `--list-envs` | List environments and refresh `environments.log` in the workspace |
| `--storage project/system` | Use project storage (default) or the system runtime |
| `--halt` / `--start` / `--restart` | Stop, start or restart an existing container |
| `-o OS_VERSION` | Specify OS version (see table above) |
| `-m MODE` | Build mode: `slim`, `minimal` or `full` (default: full) |
| `-b`   | Build image, run container, and show IP     |
| `-r`   | Create from a local image. Use `--start` to resume      |
| `-i`   | Show the SSH port and container IP when available                      |
| `-s`   | Stop and remove the container               |
| `-c`   | Show current configuration                  |
| `-w, --workspace-dir DIR` | Root for homes and code, defaults to the project’s `workspace/` |
| `-a, --ssh-bind-address IP` | Host SSH bind address, default `127.0.0.1` |
| `-P, --ssh-host-port PORT` | Host SSH port, unnamed environments default to `2222`, use `0` for a random port |
| `--ssh-key FILE` / `auto` / `none` | Mount a public key at creation and copy it to the SSH volume on startup |
| `--add-ssh-key FILE` / `auto` | Add a persistent login key to a running environment |
| `--ssh-loginuid auto/strict` | Check for inherited audit IDs or keep the required rule |
| `--region auto/global/cn` | Select build source order |
| `--base-image REF` | Use a specific base, including a private registry or digest |
| `--snapshot REF` | Commit changes outside mounts to a local image |
| `--save FILE` / `--load FILE` | Save to a new tar file, or load it and start |
| `--push REF` / `--pull REF` | Publish an image, or download and start it |
| `--image REF` | Select the local image for `-r`, `--push` or `--save` |
| `--privileged` / `--no-privileged` | Enable (default) or disable privileged mode independently of device selection |
| `-p, --container-runtime RUNTIME` | Select runtime: `docker` or `podman`   |
| `-l`   | List available OS versions                  |
| `-h`   | Display help message                        |

**Example:**

```shell
# List available OS versions
./setup.sh -l

# Build Ubuntu 24.04 with full mode (default)
./setup.sh -o ubuntu2404 -b

# Build CentOS 8 with minimal mode
./setup.sh -o centos8 -m minimal -b

# Build and run with default settings
./setup.sh

# Stop and remove container
./setup.sh -s
```

## Build Mode Comparison

| Feature | full | minimal | slim |
|---|---|---|---|
| Shell | Zsh | Bash | Bash |
| GCC, CMake and system Python | Yes | Yes | Yes |
| Additional libraries such as Boost | Yes | Yes | Install as needed |
| LLVM, Miniconda and Zsh plugins | Best effort | No | No |

## Full Mode Features

The following describes the intended Full installation. Check available tools with `--components`.

### ZSH Configuration
- **Oh My Zsh:** Pre-installed with useful plugins (if installation succeeds)
- **Fallback Configuration:** Basic ZSH setup works even if Oh My Zsh installation fails
- **Helper Functions:** Manual installation commands available

### Development Tools
- **LLVM/Clang:** Complete toolchain (20 on Ubuntu 24.04, 18 on older Ubuntu versions) with clangd, lld, lldb
- **Python:** Miniconda distribution with conda package manager
- **Build Tools:** gcc, cmake, ninja, make, autotools
- **Additional Tools:** ripgrep, tmux, jq, and more

## Helper Commands (Full Mode Only)

Retry optional downloads from Zsh when connectivity returns.

```shell
# Install Oh My Zsh manually
install_omz

# Install ZSH plugins (after Oh My Zsh is installed)
install_zsh_plugins
```

## Minimal Mode Features

The minimal mode is designed for:
- Quick development environments
- CI/CD pipelines
- Resource-constrained environments
- Basic compilation and testing tasks

Includes:
- Essential build tools (gcc, make, cmake)
- Version control (git)
- Text editors (vim)
- Basic utilities (curl, wget, ssh)

## Customization

- You can customize the `Dockerfile` to add additional packages or configurations based on your development needs.
- Docker and Podman share the `Dockerfile` and `scripts/container/`. After `configure-sources.sh` sets up repositories, the build selects `ubuntu-packages.sh` or `centos-packages.sh` to install tools and clean the package cache. Full builds also install Zsh and LLVM. On startup, `entrypoint.sh` maps user IDs and starts SSH.
- On the host, `setup.sh` loads `scripts/runtime.sh` to start a dedicated Docker daemon or select storage for local Podman. The user proxy helper lives at `scripts/set_proxy.sh`.

## Reference Links
- [Docker Documentation](https://docs.docker.com/)
- [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-docker)
- [Oh My Zsh](https://ohmyz.sh/)
- [Reference Repository](https://github.com/zhiqiangzz/docker-dev.git)
