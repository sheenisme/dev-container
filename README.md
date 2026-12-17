🚀 **Welcome to the Development Container Environment project!**\
This repository provides a highly customizable development container environment with Podman-first defaults, Docker compatibility, and convenient scripts for building and managing development containers.\
**We welcome everyone to contribute, improve, and keep this project up to date together!**

🚀 **欢迎来到开发用容器环境项目！**\
本仓库提供了高度可定制的开发容器环境，默认优先使用 Podman，同时兼容 Docker，并内置了便捷脚本用于构建和管理开发容器。\
**欢迎大家共同参与、完善和持续更新本项目！**

[🇬🇧 English](https://github.com/sheenisme/dev-container/blob/main/README.md) | [🇨🇳 中文](https://github.com/sheenisme/dev-container/blob/main/README.zh-CN.md)

---

# 🐳 Development Container Environment

[![CI](https://github.com/sheenisme/dev-container/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/sheenisme/dev-container/actions/workflows/build.yml)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue.svg)](LICENSE)

[Quick start](#quick-start) · [Toolchains](#choose-a-toolchain) · [GPU and Ascend](#gpu-and-ascend) · [Daily use](#daily-use) · [Documentation](docs/README.md)

Use one Linux host for a lightweight C++ build environment and a separate Ascend development environment. Give each a name to manage its image, SSH port, code and home directory independently. Your source files and editor settings survive container replacement.

## Quick start

### 1. Choose a runtime

Install Git, Bash and one of the following runtimes on the Linux host. The first build needs network access to download a base image and packages.

| Host setup | Options for creation and management | Images and cache |
| --- | --- | --- |
| Local Podman as a regular user | `-p podman` | Project `.runtime/` |
| Access to an existing Docker service | `-p docker --storage system` | Existing Docker storage |
| Root access and a local `dockerd` for a separate daemon | `-p docker` | Project `.runtime/` |

Without `-p`, setup prefers Podman and falls back to project Docker. The examples below use automatic selection. If you specify a runtime, storage location or workspace, reuse those options in later commands.

For shared checkouts, [pin Docker storage per host](docs/runtime.md#pin-docker-storage-per-host). Both commands then default to that host’s project Docker.

### 2. Create a named environment

> [!IMPORTANT]
> New containers run privileged by default. Setup detects NVIDIA GPUs, Ascend NPUs, CANN and SSH public keys. Use trusted images only. Privileged Docker containers can access all host devices even when you select specific cards.

```bash
git clone https://github.com/sheenisme/dev-container.git
cd dev-container
./setup.sh --name dev -c    # Preview configuration and mount paths
./setup.sh --name dev       # Build and start Ubuntu 22.04 Full
```

For an unprivileged CPU environment, use this command instead.

```bash
./setup.sh --name cpu -m slim --no-privileged --gpu none --ascend none --cann none
```

### 3. Connect and verify

Open a shell directly on the host, or look up the assigned port to connect with SSH or VS Code Remote - SSH.

```bash
./setup.sh --name dev --shell
# Inside the container
whoami                    # sheen
gcc --version
cd ~/workspace
exit
```

Back on the host, run `cat workspace/environments.log`. Find your environment and copy its SSH command. The port below is an example.

```text
[dev] running  ubuntu2204  full  dev_ubuntu2204_full_alice-dev
  SSH bind   127.0.0.1:50641
  SSH        ssh -p 50641 sheen@127.0.0.1
```

- **SSH keys**. Setup uses a single valid public key from the host's `~/.ssh/` automatically. If you have several, specify `--ssh-key PATH` at creation. To add a key later, use `./setup.sh --name dev --add-ssh-key auto`.
- **Passwords**. Images have no shared password. Run the command on the `Reset SSH/sudo password` line on the host to set a password for `sheen`. The log contains no passwords or private keys.
- **Remote hosts**. SSH listens on the host's loopback address by default. From a laptop, use the host as a jump server with `ssh -J alice@server -p 50641 sheen@127.0.0.1`. Substitute your account, server and assigned port.

## Choose a toolchain

Select an OS with `-o`. Options are `ubuntu2004`, `ubuntu2204` (default), `ubuntu2404`, `centos7` and `centos8` (Stream 8). Use `-m` to choose the build mode.

| Mode | Best for | Tools |
| --- | --- | --- |
| `slim` | Quick builds and CI | Bash, SSH, Git, GCC/G++, CMake, Make and system Python |
| `minimal` | C++ or Python projects with library dependencies | Bash, additional libraries and Python development tools |
| `full` (default) | Interactive development | Zsh, plus optional downloads for LLVM, Miniconda, Oh My Zsh and plugins |

```bash
./setup.sh --name build -o ubuntu2404 -m minimal
./setup.sh --name dev --components      # Check installed tools
./setup.sh --name dev --repair-tools    # Retry missing Full home tools online
```

## GPU and Ascend

Run `./setup.sh --doctor` to inspect the host first. Pick the example that matches your hardware. The Ascend example requires CANN on the host.

```bash
# NVIDIA GPUs 0 and 1
./setup.sh --name gpu-dev -o ubuntu2404 --gpu 0,1

# Ascend with the host toolkit, tested as the development user
./setup.sh --name npu-dev -o ubuntu2404 -m full --ascend all --cann host
./setup.sh --name npu-dev --check-cann
./setup.sh --name npu-dev --check-ascend-user
```

`--check-cann` compiles and links the [ACLNN sample](tests/ascend-add.cpp). To test computation, `--check-ascend-user` runs vector addition as `sheen` on logical device 0. Expect `6 8 10 12`. If you see `-8020`, compare with `--check-ascend` as root in a trusted container and check user access and device allocation. Install PyTorch and `torch_npu` separately if needed.

## Daily use

| Task | Host command |
| --- | --- |
| List environments and refresh the log | `./setup.sh --list-envs` |
| Find the SSH port | `./setup.sh --name dev -i` |
| Read startup logs | `./setup.sh --name dev --logs` |
| Stop and keep the container | `./setup.sh --name dev --halt` |
| Resume the environment | `./setup.sh --name dev --start` |
| Check disk usage | `./setup.sh --name dev --disk-usage` |

For shortcuts, run `./setup.sh --install-cli` and add `~/.local/bin` to `PATH`. Try `dc envs`, `dc shell dev` and `dc stop dev`. **The dc helper defaults to project Docker.** For Podman, use `dc -p podman envs`.

### What persists?

| Host path | Container path | Contents |
| --- | --- | --- |
| `workspace/dev/` | `/home/sheen/workspace` | Source code and build outputs |
| `workspace/homes/dev/` | `/home/sheen` | SSH, shell settings, VS Code Server and Conda environments |
| `workspace/environments.log` | Host only | Status, ports, login and password reset commands |

`--halt` keeps the whole container. Removing it with `-s` preserves both mounted directories. Before removal or replacement, back up changes outside those mounts, including files in `/opt`. An existing home hides the new image's user settings. Choose a fresh name to try a clean Full installation.

## Documentation and contributions

- [Quick start](docs/QUICKSTART.md#english) · [Examples](docs/EXAMPLES.md) · [Options and tools](docs/reference.md)
- [Multiple environments and dc](docs/environments.md) · [Image migration](docs/EXAMPLES.md#migration) · [Storage and devices](docs/runtime.md)
- [SSH, proxies and troubleshooting](docs/troubleshooting.md) · [Changelog](docs/changelog.md) · [License](LICENSE)

[Issues](https://github.com/sheenisme/dev-container/issues) and pull requests are welcome. Include the host OS, runtime, build mode, sanitized reproduction commands and error messages in bug reports. See the [CI test matrix](docs/README.md#ci) before contributing changes.
