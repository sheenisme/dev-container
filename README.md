🚀 **Welcome to the Development Container Environment project!**  
This repository provides a highly customizable development container environment with Podman-first defaults, Docker compatibility, and convenient scripts for building and managing development containers.  
**We welcome everyone to contribute, improve, and keep this project up to date together!**

🚀 **欢迎来到开发用容器环境项目！**  
本仓库提供了高度可定制的开发容器环境，默认优先使用 Podman，同时兼容 Docker，并内置了便捷脚本用于构建和管理开发容器。  
**欢迎大家共同参与、完善和持续更新本项目！**

[🇬🇧 English](README.md) | [🇨🇳 中文](README.zh-CN.md)

---

# 🐳 Development Container Environment

A customized development container environment with pre-installed tools, designed to be resilient, easy to set up, and friendly to both Podman and Docker workflows.

**📚 Documentation:**
- [Quick Start Guide](docs/QUICKSTART.md) - Get started in 3 steps
- [Configuration Examples](docs/EXAMPLES.md) - Detailed configuration examples

---

## 📦 Prerequisites

- Podman is the default preferred runtime
- Docker is also supported as a fallback or explicit runtime choice
- For Podman: working Podman rootless setup or Podman machine
- For Docker: user added to the docker group or root privileges

### Runtime behavior

- Default runtime priority: `podman` → `docker`
- Both runtimes default to `workspace/` next to `setup.sh`, regardless of the calling directory. Override the root with `-w DIR` and preview the paths with `-c`.

For example, `./setup.sh -p docker -o ubuntu2404 -m full` uses these paths.

| Host path relative to the project | Container path | Contents |
|---|---|---|
| `workspace/homes/dev_ubuntu2404_full_sheen/` | `/home/sheen` | Dotfiles, `.ssh`, `.vscode-server`, Miniconda and caches |
| `workspace/dev_ubuntu2404_full_sheen/` | `/home/sheen/workspace` | Project code, retaining the previous layout |

On first use the script copies the image's initial home into an empty host directory. Existing files survive container replacement and `-s`. Rebuilding the image leaves a populated home unchanged. Choose another `-w` for a fresh environment. The Docker daemon still stores images, build cache, logs and unmounted paths.

Git and the build context exclude the default `workspace/`. Protect private SSH keys stored there. Before replacing an older container, back up its unmounted home files. Use the previous `-w` root to keep using existing project code.

### Docker vs Podman

| Runtime | Default behavior | Typical use |
|--------|------------------|-------------|
| Podman | Preferred by default | Rootless container development, modern Linux workflows |
| Docker | Supported fallback | Traditional Docker-based development setups |

---

## 🚀 Quick Start

The easiest way to set up the environment is to use the provided setup script:

```shell
# Make the script executable
chmod +x setup.sh

# Run the setup script with default settings (Ubuntu 22.04, full mode)
# Podman is preferred by default
./setup.sh

# Force Podman explicitly
./setup.sh -p podman

# Explicitly use Docker when needed
./setup.sh -p docker -a 127.0.0.1 -P 2222

# Or specify OS version and build mode
./setup.sh -o ubuntu2404 -m full       # Ubuntu 24.04, full mode
./setup.sh -o ubuntu2004 -m minimal    # Ubuntu 20.04, minimal mode
./setup.sh -o centos8 -m full          # CentOS Stream 8, full mode
./setup.sh -p podman -o ubuntu2204 -b
```

### Build Modes

The project supports two build modes:

- **full** (default): Includes all development tools
  - LLVM/Clang toolchain (20 on Ubuntu 24.04, 18 on older Ubuntu versions)
  - ZSH with Oh My Zsh and plugins
  - Miniconda Python distribution
  - Complete development environment

- **minimal**: Lightweight installation
  - Essential tools only (gcc, git, vim, etc.)
  - Bash shell (no ZSH)
  - No LLVM/Clang
  - No Miniconda
  - Faster build time and smaller image size

### Supported OS Versions

| OS Version | Base Image | Description |
|------------|------------|-------------|
| `ubuntu2004` | Ubuntu 20.04 | Focal Fossa (LTS) |
| `ubuntu2204` | Ubuntu 22.04 | Jammy Jellyfish (LTS) - **Default** |
| `ubuntu2404` | Ubuntu 24.04 | Noble Numbat (LTS) |
| `centos7` | CentOS 7 | CentOS 7 |
| `centos8` | CentOS Stream 8 | CentOS Stream 8 |

### Script Options

You can use the following options with `setup.sh`:

| Option | Description                                 |
|--------|---------------------------------------------|
| `-o OS_VERSION` | Specify OS version (see table above) |
| `-m MODE` | Build mode: `minimal` or `full` (default: full) |
| `-b`   | Build image, run container, and show IP     |
| `-r`   | Run container and show IP (skip build)      |
| `-i`   | Show container IP only                      |
| `-s`   | Stop and remove the container               |
| `-c`   | Show current configuration                  |
| `-w, --workspace-dir DIR` | Root for homes and code, defaults to the project’s `workspace/` |
| `-a, --ssh-bind-address IP` | Host SSH bind address, default `127.0.0.1` |
| `-P, --ssh-host-port PORT` | Host SSH port, default `2222`, use `0` for a random port |
| `--ssh-key FILE` | Mount an OpenSSH public key read-only |
| `--region auto/global/cn` | Select build source order |
| `--base-image REF` | Use a specific base, including a private registry or digest |
| `--snapshot REF` | Commit changes outside mounts to a local image |
| `--save FILE` / `--load FILE` | Save to a new tar file, or load it and start |
| `--push REF` / `--pull REF` | Publish an image, or download and start it |
| `--image REF` | Select the local image for `-r`, `--push` or `--save` |
| `--privileged` | Opt into privileged mode only for trusted environments |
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

### Networking, locale and login

The runtime, workspace, SSH bind address and port are CLI options only. Their previous environment variables are ignored. Preview settings with `-c`.

- `--region auto` checks the local cache first. For Ubuntu, pulls try Docker Hub, [Google's cache](https://docs.cloud.google.com/artifact-registry/docs/pull-cached-dockerhub-images) and [DaoCloud](https://docs.daocloud.io/tf/community/mirror/) in sequence. Each candidate gets 90 seconds when `timeout` is available. Mirrors may lack some tags. Use `--base-image` to restrict the build to a trusted base matching `-o`.
- `--region cn` prefers Chinese mirrors. `--region global` skips them. The Dockerfile supports upstream and Tsinghua sources for system packages, LLVM and Miniconda. Some dependencies still require upstream access, including the LLVM signing key and GitHub.
- `HTTP_PROXY` and `HTTPS_PROXY` apply to build steps. For a timeout at `FROM`, check the [Docker daemon proxy](https://docs.docker.com/engine/daemon/proxy/). The script leaves host settings untouched.
- The default is Pacific time in Oregon (OR), USA (`America/Los_Angeles`), with automatic daylight saving adjustments. The `en_US.UTF-8` locale supports Chinese text and filenames. Try `LANG=zh_CN.UTF-8 date` for Chinese output.
- Images ship without a shared password. Start with `--ssh-key "$HOME/.ssh/id_ed25519.pub"` or set an SSH and sudo password with `docker exec -it dev_ubuntu2404_full_sheen passwd sheen`. Adjust the name to your configuration. Connect with `ssh -p 2222 sheen@127.0.0.1`.
- Privileged mode is off by default. Use `--privileged` only for trusted images that require it.

### Move between machines

Build once on the source machine. Replace the registry with your private repository and authenticate on both machines as needed. See [migration examples](docs/EXAMPLES.md#migration) for snapshots and offline transfers.

```bash
./setup.sh -p docker -o ubuntu2404 -m full -w /data/us
docker login registry.example.com
./setup.sh -p docker -o ubuntu2404 --push registry.example.com/team/dev:24.04-v1
```

On the new machine, clone this project and run the following. Image labels provide the OS and build mode automatically.

```bash
docker login registry.example.com
./setup.sh -p docker --pull registry.example.com/team/dev:24.04-v1 -w /data/sg --ssh-key "$HOME/.ssh/id_ed25519.pub"
```

Project code lives under `/data/sg/dev_ubuntu2404_full_sheen`, and the home under `/data/sg/homes/dev_ubuntu2404_full_sheen`. Publishing uses the built image by default. Use `--snapshot` for later changes outside mounts, such as tools in `/opt`. Sync both mounted directories separately, including any Conda environments you added in the home. Check for credentials before sharing and restore only trusted images for a compatible CPU.

---

## 🏗️ Container Details

- **Default container user:** `sheen`
- **Container naming:** Containers are named based on OS version and build mode
  - Format: `dev_<os_version>_<mode>_<username>`
  - Example: `dev_ubuntu2204_full_sheen`
- **SSH enabled:** Port 22 is exposed for SSH access
- **GPU support:** Automatically enabled if NVIDIA runtime is available
- **Shell:** ZSH (full mode) or Bash (minimal mode)

---

## 🛠️ Common Commands

### Container Management

```shell
# Podman flow (default)
podman ps --filter "label=user=$container_user_name"
podman start $container_name
podman stop $container_name
podman exec -it $container_name zsh
podman logs $container_name
podman rm -f $container_name

# Docker flow (optional, explicit runtime)
docker ps --filter "label=user=$container_user_name"
docker start $container_name
docker stop $container_name
docker exec -it $container_name zsh
docker logs $container_name
docker rm -f $container_name
```

### SSH Connection

```shell
# Query connectivity info (IP if available + forwarded SSH port)
./setup.sh -i

# Podman direct-IP SSH example (when IP is available)
container_ip=$(podman inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $container_name)
echo "Container IP: $container_ip"
echo "SSH command: ssh -o ProxyCommand='ssh cyclab-server \"podman unshare --rootless-netns nc %h %p\"' $container_user_name@$container_ip"

# Podman port-forward SSH example (recommended fallback when IP is not available)
forwarded_port=$(podman port $container_name 22/tcp | head -n1 | awk -F: '{print $NF}')
echo "SSH command: ssh -p $forwarded_port $container_user_name@127.0.0.1"

# Docker SSH example
container_ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $container_name)
echo "SSH command: ssh $container_user_name@$container_ip"
```

In many rootless Podman environments, direct container IP may be unavailable. In that case, use forwarded SSH port access.

### File Transfer

```shell
# Copy files from host to container
docker cp /path/to/local/file $container_name:/home/$container_user_name/

# Copy files from container to host
docker cp $container_name:/home/$container_user_name/file /path/to/local/
```

---

## 🌐 Proxy Configuration

A helper script is provided for proxy management:

```shell
cd scripts
./set_proxy.sh -s [PROXY_URL]   # Set proxy (use default if not provided)
./set_proxy.sh -u               # Unset proxy
./set_proxy.sh -t               # Test proxy connection
./set_proxy.sh -st              # Show current proxy status
./set_proxy.sh -h               # Show help
```

- The script will also configure proxy for `git`, `npm`, `pip`, and `conda` if available.

---

## 🧩 ZSH and Development Tools

### Build Mode Comparison

| Feature | Full Mode | Minimal Mode |
|---------|-----------|--------------|
| Shell | ZSH with Oh My Zsh | Bash |
| LLVM/Clang | ✅ Ubuntu 24.04 v20, 20.04/22.04 v18 | ❌ |
| Python Distribution | Miniconda | System Python 3 |
| Development Tools | Complete set | Essential only (gcc, git, cmake) |
| Image Size | Larger (~2-3GB) | Smaller (~800MB-1GB) |
| Build Time | Longer (~10-15 min) | Faster (~5-8 min) |

### Full Mode Features

The full mode container includes:

#### ZSH Configuration
- **Oh My Zsh:** Pre-installed with useful plugins (if installation succeeds)
- **Fallback Configuration:** Basic ZSH setup works even if Oh My Zsh installation fails
- **Helper Functions:** Manual installation commands available

#### Development Tools
- **LLVM/Clang:** Complete toolchain (20 on Ubuntu 24.04, 18 on older Ubuntu versions) with clangd, lld, lldb
- **Python:** Miniconda distribution with conda package manager
- **Build Tools:** gcc, cmake, ninja, make, autotools
- **Additional Tools:** ripgrep, tmux, jq, and more

### Helper Commands (Full Mode Only)

If Oh My Zsh didn't install (you'll see a message when you log in), you can use these commands:

```shell
# Install Oh My Zsh manually
install_omz

# Install ZSH plugins (after Oh My Zsh is installed)
install_zsh_plugins
```

### Minimal Mode Features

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

---

## 🧩 Troubleshooting

### Common Issues

1. **Docker permission issues**
   - Ensure your user is in the docker group: `sudo usermod -aG docker $USER`
   - Log out and log back in for changes to take effect

2. **Network connectivity issues**
   - If the container can't access the internet, try setting HTTP/HTTPS proxies
   - Use the proxy helper script or set environment variables
   - Oh My Zsh and plugins may not install if there's no internet connection, but the container will still work

3. **Container startup failures**
   - Check container logs: `docker logs $container_name`
   - Verify GPU support if attempting to use it: `docker info | grep -i runtime`

4. **SSH permission issues**
   - If you encounter permission problems after SSH login:
     1. First login to the container via terminal: `docker exec -it $container_name zsh`
     2. Then use sudo to modify home directory permissions: `sudo chmod -R 700 /home/$container_user_name/.ssh`

5. **ZSH configuration issues**
   - If Oh My Zsh didn't install properly, use the `install_omz` helper function
   - If plugins aren't working, use the `install_zsh_plugins` function
   - Make sure to restart your shell after installing plugins

---

## 🎨 Customization

- You can customize the `Dockerfile` to add additional packages or configurations based on your development needs.
- Scripts in the `scripts/` directory can be extended for more automation.

---

## 📚 Reference Links
- [Docker Documentation](https://docs.docker.com/)
- [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-docker)
- [Oh My Zsh](https://ohmyz.sh/)
- [Reference Repository](https://github.com/zhiqiangzz/docker-dev.git)

---

## 📝 Changelog

- **2026-01-29**: (V0.2.0) Added multi-OS support and build modes
  - Support for Ubuntu 20.04, 22.04, 24.04
  - Support for CentOS 7, Stream 8
  - Two build modes: minimal and full
  - Flexible configuration via command-line options
- **2025-05-30**: (V0.1.1) Fixed workspace mounting and added resilient ZSH configuration
- **2025-05-29**: (V0.1.0) Initial release
