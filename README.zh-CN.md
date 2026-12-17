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

[快速开始](#快速开始) · [选择工具链](#选择工具链) · [GPU 与 Ascend](#gpu-与-ascend) · [日常管理](#日常管理) · [文档目录](docs/README.md)

在同一台 Linux 机器上，你可以用一个轻量环境编译 C++，用另一个完整环境开发 Ascend 算子。给它们起不同的名字，就能分别管理镜像、SSH 端口、代码和用户配置。重建容器后，原来的代码和编辑器配置仍在。

## 快速开始

### 1. 选择运行时

在 Linux 宿主机上准备 Git、Bash 和下列任一运行时。首次构建需要联网下载基础镜像和软件包。

| 你的环境 | 创建和管理时使用的选项 | 镜像和缓存位置 |
| --- | --- | --- |
| 普通用户，已安装本地 Podman | `-p podman` | 项目 `.runtime/` |
| 有权使用现有 Docker 服务 | `-p docker --storage system` | 现有 Docker 服务的存储目录 |
| 以 root 运行，有本机 `dockerd`，希望单独管理镜像 | `-p docker` | 项目 `.runtime/` |

省略 `-p` 时，脚本优先选择 Podman，其次选择项目 Docker。下文使用自动选择。若手动指定运行时、存储目录或工作区，后续命令也要沿用这些选项。

共享仓库时可[按机器固定 Docker 存储](docs/runtime.zh-CN.md#为当前机器固定-docker-存储)。保存后，两个入口默认使用这台机器的项目 Docker。

### 2. 创建命名环境

> [!IMPORTANT]
> 默认创建特权容器，并自动检测 NVIDIA GPU、Ascend NPU、CANN 和 SSH 公钥。请只使用可信镜像。特权 Docker 容器可以访问全部宿主机设备，指定卡号不能隔离设备。

```bash
git clone https://github.com/sheenisme/dev-container.git
cd dev-container
./setup.sh --name dev -c    # 预览配置和挂载路径
./setup.sh --name dev       # 构建 Ubuntu 22.04 Full 并启动
```

只需要普通 CPU 开发环境时，可以改用以下命令创建一个非特权容器。

```bash
./setup.sh --name cpu -m slim --no-privileged --gpu none --ascend none --cann none
```

### 3. 登录并验证

在宿主机直接进入容器，或者查看自动分配的 SSH 端口，通过 SSH 或 VS Code Remote - SSH 连接。

```bash
./setup.sh --name dev --shell
# 在容器内执行
whoami                    # sheen
gcc --version
cd ~/workspace
exit
```

回到宿主机后，运行 `cat workspace/environments.log`。找到环境名对应的段落，复制其中的 SSH 命令。以下是节选示例，实际端口以你的日志为准。

```text
[dev] running  ubuntu2204  full  dev_ubuntu2204_full_alice-dev
  SSH bind   127.0.0.1:50641
  SSH        ssh -p 50641 sheen@127.0.0.1
```

- **登录密钥**：默认使用宿主机 `~/.ssh/` 下唯一有效的公钥。有多把时，创建时用 `--ssh-key 公钥路径` 指定。已有环境可用 `./setup.sh --name dev --add-ssh-key auto` 补装。
- **修改密码**：镜像没有共享密码。在宿主机执行日志中 `Reset SSH/sudo password` 一行的命令，为 `sheen` 设置密码。日志不保存密码或私钥。
- **远程服务器**：默认 SSH 只监听宿主机回环地址。从笔记本连接时，可用 `ssh -J alice@server -p 50641 sheen@127.0.0.1`，替换跳板机账号、地址和端口。

## 选择工具链

用 `-o` 选择系统，支持 `ubuntu2004`、`ubuntu2204`（默认）、`ubuntu2404`、`centos7` 和 `centos8`（Stream 8）。用 `-m` 控制安装内容。

| 模式 | 适用场景 | 工具 |
| --- | --- | --- |
| `slim` | 快速编译、CI | Bash、SSH、Git、GCC/G++、CMake、Make、系统 Python |
| `minimal` | 需要额外开发库的 C++ 或 Python 项目 | Bash、扩展开发库、Python 开发工具 |
| `full`（默认） | 日常交互开发 | Zsh，并尝试安装 LLVM、Miniconda、Oh My Zsh 和插件 |

```bash
./setup.sh --name build -o ubuntu2404 -m minimal
./setup.sh --name dev --components      # 查看实际安装结果
./setup.sh --name dev --repair-tools    # 联网重试缺失的 Full 用户工具
```

## GPU 与 Ascend

先运行 `./setup.sh --doctor` 检查宿主机。以下示例按硬件选择，Ascend 示例要求宿主机已安装 CANN。

```bash
# NVIDIA，选择第 0 和第 1 张卡
./setup.sh --name gpu-dev -o ubuntu2404 --gpu 0,1

# Ascend，挂载宿主机工具包并以开发用户验证
./setup.sh --name npu-dev -o ubuntu2404 -m full --ascend all --cann host
./setup.sh --name npu-dev --check-cann
./setup.sh --name npu-dev --check-ascend-user
```

`--check-cann` 只编译、链接 [ACLNN 样例](tests/ascend-add.cpp)。`--check-ascend-user` 以 `sheen` 在逻辑卡 0 上执行向量加法，成功时输出 `6 8 10 12`。遇到 `-8020` 时，可在可信容器中用 `--check-ascend` 对比 root 的计算结果，再检查用户权限和设备分配。PyTorch 和 `torch_npu` 需要另行安装。

## 日常管理

| 任务 | 宿主机命令 |
| --- | --- |
| 列出环境并刷新日志 | `./setup.sh --list-envs` |
| 查询 SSH 端口 | `./setup.sh --name dev -i` |
| 查看启动日志 | `./setup.sh --name dev --logs` |
| 停止并保留容器 | `./setup.sh --name dev --halt` |
| 恢复运行 | `./setup.sh --name dev --start` |
| 查看磁盘占用 | `./setup.sh --name dev --disk-usage` |

常用项目 Docker 时，可以运行 `./setup.sh --install-cli`，将 `~/.local/bin` 加入 `PATH` 后使用 `dc envs`、`dc shell dev` 和 `dc stop dev`。**`dc` 默认使用项目 Docker**，Podman 用户可用 `dc -p podman envs`。

### 哪些数据会保留？

| 宿主机路径 | 容器内路径 | 内容 |
| --- | --- | --- |
| `workspace/dev/` | `/home/sheen/workspace` | 项目代码、编译产物 |
| `workspace/homes/dev/` | `/home/sheen` | SSH、Shell 配置、VS Code Server、Conda 环境 |
| `workspace/environments.log` | 仅宿主机 | 环境状态、端口、登录与改密命令 |

`--halt` 保留整个容器，`-s` 会删除容器并保留两个挂载目录。替换或删除前，请备份 `/opt` 等挂载目录之外的改动。已有主目录会覆盖新镜像自带的用户配置。想试用全新的 Full 工具链，可以换一个环境名。

## 文档与贡献

- [快速入门](docs/QUICKSTART.md#中文) · [配置示例](docs/EXAMPLES.md) · [脚本参数与工具](docs/reference.zh-CN.md)
- [多环境管理与 dc](docs/environments.zh-CN.md) · [镜像迁移](docs/EXAMPLES.md#migration) · [存储和设备](docs/runtime.zh-CN.md)
- [SSH、代理与故障排查](docs/troubleshooting.zh-CN.md) · [更新日志](docs/changelog.zh-CN.md) · [许可证](LICENSE)

欢迎提交 [Issue](https://github.com/sheenisme/dev-container/issues) 或 Pull Request。反馈问题时请附上宿主机系统、运行时、构建模式、脱敏后的复现命令和报错。提交改动前可参考 [CI 测试矩阵](docs/README.md#ci)。
