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
- Rootless Podman on Linux maps your host account to `sheen` (1000:1000) inside the container. Files you create in the mounted directories belong to you on the host.
- Project Docker requires Linux, root privileges and local `dockerd`. Non-root users can use local Podman.

### Use `dc` for project Docker

[V2.3.1 release notes](docs/releases/V2.3.1.md)

Optionally install `dc` from the repository root. Add `~/.local/bin` to PATH and remove any old dc shell function. The symlink follows this checkout. You can also run `./scripts/dc` directly.

```bash
./setup.sh --install-cli
dc doctor
dc ps -a
dc images
dc system df
dc --storage-dir /data/private-runtime ps
dc -p podman envs
dc shell research
dc stop research
dc start research
dc components research
dc repair-tools research
```

Run `source <(dc completion bash)` or `source <(dc completion zsh)` for completion. Default is project Docker. Reuse your original storage and workspace options. Managed commands check ownership and stop preserves the container. Raw commands including logs and `dc engine CMD` bypass ownership checks.

### Devices, diagnostics and build modes

```bash
./setup.sh -p docker --doctor
./setup.sh -p docker --name npu -o ubuntu2404 -m slim
./setup.sh -p docker --name npu --check-cann
./setup.sh -p docker --name npu --check-ascend
./setup.sh -p docker --name custom -m slim --device /dev/dri/renderD128
./setup.sh -p docker --name npu --save npu.tar
```

- Creation and replacement detect Ascend, CANN, NVIDIA and SSH public keys by default. Preview local detection with `-c`. Starting, restarting or inspecting existing containers leaves their configuration unchanged.
- **New containers default to privileged mode on NVIDIA GPU, Ascend NPU and CPU-only hosts.** Use trusted images only. Pass `--no-privileged` to disable it. Device selectors such as `--gpu none` and `--ascend none` control runtime configuration only. Privileged Docker can access all host devices.
- `--ascend-runtime auto` uses manual read-only driver mounts on privileged Docker and prefers a registered `ascend` runtime on unprivileged Docker. Override with `native` or `manual`. Project Docker registers the installed runtime on startup.
- `--cann auto` mounts an available host toolkit at `/usr/local/Ascend/ascend-toolkit` read-only, including for compilation without devices. Use `--cann host` to require the toolkit or `--cann none` to skip it. Repeat `--device` for additional local nodes.
- Login shells load the CANN environment. For direct Docker exec shells run `source /usr/local/Ascend/ascend-toolkit/set_env.sh`. Install frameworks such as torch_npu separately.
- `dc check-cann npu` compiles and links the [ACLNN example](tests/ascend-add.cpp) as sheen inside the container. `dc check-ascend npu` additionally runs vector addition on logical NPU 0 and verifies 6, 8, 10, 12. Only the second check verifies computation. For driver errors 87 or -8020, confirm allocation with the administrator and consult [Huawei’s troubleshooting guide](https://www.hiascend.com/document/caselibrary/detail/topic_0000002238354198).
- `--check-ascend` and its alias `--check-ascend-root` run as container root. Use only in trusted environments. `--check-ascend-user` runs the same computation as `sheen` without automatic elevation. Component reports and `--check-cann` also use `sheen`. Membership in the sudo group permits administrative commands through sudo while login sessions retain the user's UID.
- `--doctor` works offline. Add `--check-network` for external probes. Named `--save` and `--push` verify the original source. Pass `--image REF` explicitly if tags have changed.
- Slim includes SSH, Git, GCC/G++, CMake, Make and system Python. Minimal retains additional development libraries. Optional Full tools are best effort unless `--strict-tools` is set at build time. On new running images use `--components` to check actual availability and `--repair-tools` to retry missing Full home downloads. Rebuild for system tools. Existing homes override image defaults.

### Runtime behavior

- Default runtime priority: `podman` → `docker`
- Both runtimes default to `workspace/` next to `setup.sh`, regardless of the calling directory. Override the root with `-w DIR` and preview the paths with `-c`.

For example, `./setup.sh -p docker -o ubuntu2404 -m full` uses these paths.

| Host path relative to the project | Container path | Contents |
|---|---|---|
| `workspace/homes/dev_ubuntu2404_full_sheen/` | `/home/sheen` | Dotfiles, `.ssh`, `.vscode-server`, Miniconda and caches |
| `workspace/dev_ubuntu2404_full_sheen/` | `/home/sheen/workspace` | Project code, retaining the previous layout |

On first use the script copies the image's initial home into an empty host directory. Existing files survive container replacement and `-s`. Rebuilding the image leaves a populated home unchanged. Choose another `-w` for a fresh environment.

Git and the build context exclude the default `workspace/`. Protect private SSH keys stored there. Before replacing an older container, back up its unmounted home files. Use the previous `-w` root to keep using existing project code.

### Project runtime storage

The default `--storage project` stores images, build cache, writable layers, volumes and temporary downloads under `.runtime/` next to `setup.sh`. Each runtime, machine and UID gets a separate directory. Sockets, locks and live state use short local paths. Git and the build context exclude `.runtime/`. It holds persistent data, so avoid deleting it as temporary cache.

```bash
./setup.sh -p docker -c                    # Preview settings without starting a daemon
./setup.sh -p docker --engine info         # Start or reuse project Docker
./setup.sh -p docker --engine system df    # Inspect project Docker usage
./setup.sh -p podman --engine system df    # Inspect project Podman usage
./setup.sh -p docker --daemon-stop         # Stop idle project Docker and keep its data
```

- Choose a dedicated private directory (mode 700) with `--storage-dir DIR`. Use that path on subsequent commands. The `-w` option controls only home and code mounts.
- Docker uses its own Unix socket, configuration and data root. Existing system images stay in their original store. Only `--storage system` selects the existing client configuration. Use `--engine` for project commands since bare Docker or Podman commands may target shared resources. Docker lists [running multiple daemons](https://docs.docker.com/reference/cli/dockerd/#run-multiple-daemons) as experimental.
- Project Docker disables bridge and firewall management and uses host networking. SSH listens on `127.0.0.1:2222` by default. Use `-P 0` with Python 3 to pick a free port. Containers can reach host-local services and their own listeners use host ports directly. Use trusted images and check listening addresses and port conflicts.
- On NFS, rootful Podman requires `fuse-overlayfs` and `/dev/fuse`. Support varies by storage server. For [rootless Podman](https://docs.podman.io/en/latest/markdown/podman.1.html#rootless-mode), point `--storage-dir` at a local filesystem.
- Both Ubuntu modes install `apt-utils` with the initial certificates. A debconf deferral message can still appear before that package is configured.
- Ubuntu images keep the package indexes from the build so you can run `sudo apt install <package>` immediately. Run `sudo apt update` first for older images or if a download returns 404.

### Automatic Docker storage driver selection

Run `./setup.sh -p docker --engine info --format '{{.Driver}} {{.DockerRootDir}}'` to start or reuse the project daemon and check its driver and data path without building an image.

- With `--storage-driver auto` (default), new stores try `overlay2` first. Recognized network filesystems start with `fuse-overlayfs`. If Docker rejects a driver, setup tries the next one in the order `overlay2` → `fuse-overlayfs` → `vfs`. Missing FUSE support skips the middle step.
- All attempts use the same directory, either the project's `.runtime/` or the path you choose with `--storage-dir DIR`. Setup never switches disks or connects to system Docker automatically. VFS copies layers, so full builds can take longer and require much more space.
- Existing stores reuse their driver. To select a different one, choose a fresh directory and pass `--storage-driver overlay2`, `--storage-driver fuse-overlayfs` or `--storage-driver vfs`. Explicit choices disable fallback. A full disk or unrelated startup error stops setup.

### SSH and unreliable networks in V2.1.2

- If SSH accepts a password but closes the session, check the container logs for `pam_open_session`. With `--ssh-loginuid auto`, a container with a different inherited audit UID probes the stock `pam_loginuid` rule separately. Only error 14 on that rule enables the session exception. This can leave the audit UID set to the launcher's UID, including 0. Authentication and the actual shell user stay unchanged.
- Where per-user audit attribution is mandatory, create the container with `--ssh-loginuid strict`. A failed required rule then blocks login. If the PAM probe API is unavailable, the rule stays required. Custom rules and manual fixes are preserved. This includes manual changes in snapshots.
- Full builds install a local Zsh configuration first. The shell loads only available plugins and does not run a network installer on login. Retry with `install_omz`, `install_zsh_plugins` or `install-conda` from a new Full home when the connection recovers. Reopen Zsh afterwards. Existing homes keep their startup files.
- If external LLVM downloads fail, Ubuntu tries distribution Clang, then keeps GCC. An unverified Miniconda download is never executed. System Python remains available.
- For offline use, keep the original `--storage-dir` and workspace. Use `--start` for a stopped managed environment, `-r` to create from a local image, or `--load FILE` for a trusted archive. Use `--engine start NAME` only for a verified legacy container without ownership labels. A fresh build still requires a base image and essential OS packages.

### Managing multiple environments in V2.1.1

Named environments get a free SSH port by default. Use up to 63 lowercase letters, digits, underscores or hyphens, starting with a letter or digit. The name `homes` is reserved. Names select separate containers and mount directories. Omitting the name keeps the OS and mode defaults.

```bash
./setup.sh --version
./setup.sh -p docker --name research -o ubuntu2404 --gpu 0,1
./setup.sh -p docker --name tools -o ubuntu2404 -m minimal
./setup.sh -p docker --list-envs
./setup.sh -p docker --list-images
./setup.sh -p docker --name tools --shell
./setup.sh -p docker --name tools --logs
./setup.sh -p docker --name tools --halt
./setup.sh -p docker --name tools --start
./setup.sh -p docker --name tools --restart
./setup.sh -p docker --name tools --disk-usage
./setup.sh -p docker --clean-cache --dry-run
```

The workspace root contains `environments.log` (mode `0600`). It lists status, image, paths, SSH ports and host commands to log in or reset the SSH/sudo password. No passwords or private keys are stored. Creating, starting, restarting, halting, removing or querying an environment with `--ip` refreshes this snapshot. Run `./setup.sh -p docker --list-envs` to refresh after external changes. Use the same runtime, storage and `-w` options.

- `--halt` keeps the container. `-s` removes it. Use the same runtime, workspace and storage path for subsequent commands. Replacement requires confirmation or explicit `--replace`. The project path, host UID, workspace and environment must match. Back up legacy containers and use a different name. Raw `--engine` commands bypass these checks.
- Failed SSH or mount checks restore the previous container and running state. Bind mount edits and image tags are outside rollback.
- `--gpu auto` is the default. Disable with `--gpu none`. `auto` requests all GPUs when detected. Explicit `all` or numeric lists require NVIDIA support. Project Docker registers an installed NVIDIA runtime at startup. Restart the idle project daemon after installation. Podman checks `nvidia-ctk cdi list`.
- `--clean-cache` removes unused Docker build cache or dangling project-labelled Podman images older than 24 hours only in a dedicated, marked project store. Preview scope and commands with `--dry-run`. Totals are not estimates of reclaimed space. System storage, volumes, home and code mounts are excluded. Older unmarked stores support reporting only.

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

- **slim** provides SSH, Git, GCC/G++, CMake, Make and system Python for lightweight builds.
- **minimal** keeps extra libraries, Python development tools and distribution-specific utilities with Bash.
- **full** is the default. It adds Zsh and attempts LLVM, Miniconda, Oh My Zsh and plugin installation. Availability depends on downloads and the existing home.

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
| `-m MODE` | Build mode: `slim`, `minimal` or `full` (default: full) |
| `-b`   | Build image, run container, and show IP     |
| `-r`   | Create from a local image. Use `--start` to resume      |
| `-i`   | Show container IP only                      |
| `-s`   | Stop and remove the container               |
| `-c`   | Show current configuration                  |
| `-w, --workspace-dir DIR` | Root for homes and code, defaults to the project’s `workspace/` |
| `-a, --ssh-bind-address IP` | Host SSH bind address, default `127.0.0.1` |
| `-P, --ssh-host-port PORT` | Host SSH port, default `2222`, use `0` for a random port |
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

### Networking, locale and login

The runtime, workspace, SSH bind address and port are CLI options only. Their previous environment variables are ignored. Preview settings with `-c`.

- `--region auto` checks the local cache first. For Ubuntu, pulls try Docker Hub, [Google's cache](https://docs.cloud.google.com/artifact-registry/docs/pull-cached-dockerhub-images) and [DaoCloud](https://docs.daocloud.io/tf/community/mirror/) in sequence. Each candidate gets 90 seconds when `timeout` is available. Mirrors may lack some tags. Use `--base-image` to restrict the build to a trusted base matching `-o`.
- `--region cn` prefers Chinese mirrors. `--region global` skips them. The Dockerfile supports upstream and Tsinghua sources for system packages, LLVM and Miniconda. Some dependencies still require upstream access, including the LLVM signing key and GitHub.
- `HTTP_PROXY` and `HTTPS_PROXY` apply to build steps and newly started project Docker daemons. For a timeout at `FROM`, check the [Docker daemon proxy](https://docs.docker.com/engine/daemon/proxy/). The script leaves host settings untouched.
- The default is Pacific time in Oregon (OR), USA (`America/Los_Angeles`), with automatic daylight saving adjustments. The `en_US.UTF-8` locale supports Chinese text and filenames. Try `LANG=zh_CN.UTF-8 date` for Chinese output.
- Images ship without a shared password. Start with `--ssh-key "$HOME/.ssh/id_ed25519.pub"` or set an SSH and sudo password with `./setup.sh -p docker --engine exec -it dev_ubuntu2404_full_sheen passwd sheen`. Adjust the name to your configuration. Connect with `ssh -p 2222 sheen@127.0.0.1`.
- To disable these automatic mounts and privileges, use `--ascend none --gpu none --cann none --no-privileged --ssh-key none`.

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
- **SSH enabled:** Project Docker binds the specified port directly. Other modes forward to port 22.
- **GPU support:** Auto-detected, disable with `--gpu none`
- **Shell:** ZSH (full mode) or Bash (minimal mode)

---

## 🛠️ Common Commands

### Container Management

Install the [`dc` command](#use-dc-for-project-docker) above first. These examples use an unnamed Ubuntu 24.04 Full environment.

```bash
container_name=dev_ubuntu2404_full_sheen
container_user_name=sheen
dc ps -a
dc logs "$container_name"
dc exec -it -u sheen "$container_name" zsh
./setup.sh -p docker -o ubuntu2404 --halt
./setup.sh -p docker -o ubuntu2404 --start
./setup.sh -p docker -o ubuntu2404 -i
ssh -p 2222 sheen@127.0.0.1
```

For Podman, replace `-p docker` with `-p podman` in the management commands and use dc -p podman.

### File Transfer

```shell
# Copy files from host to container
dc cp /path/to/local/file $container_name:/home/$container_user_name/

# Copy files from container to host
dc cp $container_name:/home/$container_user_name/file /path/to/local/
```

---

## 🌐 Proxy Configuration

A helper script is provided for proxy management:

```shell
cd scripts
./set_proxy.sh -s [PROXY_URL]   # Set proxy or detect a local proxy
./set_proxy.sh -u               # Unset proxy
./set_proxy.sh -t               # Test proxy connection
./set_proxy.sh -st              # Show current proxy status
./set_proxy.sh -h               # Show help
```

- The helper sets shell variables without rewriting tool configuration. Start a new login session after changes. Use `--restore` to remove its overrides. Existing homes retain old scripts. Restore any previous configuration loss from backup.

---

## 🧩 ZSH and Development Tools

### Build Mode Comparison

| Feature | full | minimal | slim |
|---|---|---|---|
| Shell | Zsh | Bash | Bash |
| GCC, CMake and system Python | Yes | Yes | Yes |
| Additional libraries such as Boost | Yes | Yes | Install as needed |
| LLVM, Miniconda and Zsh plugins | Best effort | No | No |

### Full Mode Features

The following describes the intended Full installation. Check available tools with `--components`.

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

Retry optional downloads from Zsh when connectivity returns.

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

1. **Docker permissions**
   - Project Docker requires root. Non-root users can choose local Podman. System mode requires access to the selected service.

2. **Network connectivity issues**
   - If the container can't access the internet, try setting HTTP/HTTPS proxies
   - Use the proxy helper script or set environment variables
   - Oh My Zsh and plugins may not install if there's no internet connection, but the container will still work

3. **Container startup failures**
   - Check container logs: `./setup.sh -p docker --engine logs $container_name`
   - Verify GPU support if attempting to use it: `./setup.sh -p docker --engine info | grep -i runtime`

4. **Repair SSH login after creation**

   Reuse the original runtime, storage, workspace and name. Add a public key to the running environment without a restart or rebuild.

   ```bash
   ./setup.sh -p docker --name npu-dev --add-ssh-key auto
   ./setup.sh -p docker --name npu-dev -i
   ```

   Auto selects exactly one valid `~/.ssh/*.pub` candidate. For multiple candidates or a file with any other name, use an explicit path such as `--add-ssh-key "/data/keys/my public key"`. Supply a single plain OpenSSH public key. Connect using the printed port and the matching private key on the client, e.g. `ssh -o IdentitiesOnly=yes -i ~/.ssh/id_rsa -p 50641 sheen@127.0.0.1`.

   This preserves existing entries and avoids duplicates in the persistent home’s `.ssh/authorized_keys`. Authorization survives recreation with that home. At creation, `--ssh-key auto` or a public key path uses a read-only mount instead. Keep its source file available. By default a single valid public key is mounted automatically. Choose interactively among multiple keys or supply a path in automation. Creation continues without a key when none is found. Use `--ssh-key none` to skip mounting without revoking existing entries.

5. **ZSH configuration issues**
   - If Oh My Zsh didn't install properly, use the `install_omz` helper function
   - If plugins aren't working, use the `install_zsh_plugins` function
   - Make sure to restart your shell after installing plugins

---

## 🎨 Customization

- You can customize the `Dockerfile` to add additional packages or configurations based on your development needs.
- Docker and Podman share the `Dockerfile` and `scripts/container/`. After `configure-sources.sh` sets up repositories, the build selects `ubuntu-packages.sh` or `centos-packages.sh` to install tools and clean the package cache. Full builds also install Zsh and LLVM. On startup, `entrypoint.sh` maps user IDs and starts SSH.
- On the host, `setup.sh` loads `scripts/runtime.sh` to start a dedicated Docker daemon or select storage for local Podman. The user proxy helper lives at `scripts/set_proxy.sh`.

---

## 📚 Reference Links
- [Docker Documentation](https://docs.docker.com/)
- [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-docker)
- [Oh My Zsh](https://ohmyz.sh/)
- [Reference Repository](https://github.com/zhiqiangzz/docker-dev.git)

---

## 📝 Changelog

- **2026-12-17** ([V2.3.1](docs/releases/V2.3.1.md)) Workspace environment log, Ubuntu package indexes and project Docker hostname resolution
- **2026-12-16** ([V2.3.0](docs/releases/V2.3.0.md)) Automatic device detection, privileged containers by default, Ascend compute checks and SSH key repair
- **2026-12-16** ([V2.2.0](docs/releases/V2.2.0.md)) Ascend passthrough, slim builds and offline diagnostics
- **2026-12-16** ([V2.1.2](docs/releases/V2.1.2.md)) SSH session handling, offline shell defaults and interactive login tests
- **2026-12-15** ([V2.1.1](docs/releases/V2.1.1.md)) Environment ownership, rollback, named containers, cache management, GPU selection and CentOS fixes
- **2026-12-15** ([V2.1.0](docs/releases/V2.1.0.md)) Persistent homes, project-local runtime storage and portable images
  - Select Docker or Podman and configure the workspace and SSH from the command line.
  - Use separate Ubuntu and CentOS package installers with regional mirrors.
  - See the [upgrade notes](docs/releases/V2.1.0.md) before replacing an older container.
- **2026-01-29**: (V2.0.0) Added multi-OS support and build modes
  - Support for Ubuntu 20.04, 22.04, 24.04
  - Support for CentOS 7, Stream 8
  - Two build modes: minimal and full
  - Flexible configuration via command-line options
- **2025-05-30**: (V0.1.1) Fixed workspace mounting and added resilient ZSH configuration
- **2025-05-29**: (V0.1.0) Initial release
