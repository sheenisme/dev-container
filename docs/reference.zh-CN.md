# 参数与开发工具

[项目首页](../README.zh-CN.md) · [文档目录](README.md) · [English](reference.md)

## 构建模式

- **slim** 适合快速编译和测试，包含 SSH、Git、GCC/G++、CMake、Make 和系统 Python。
- **minimal** 保留扩展开发库、Python 开发工具和发行版相关工具，默认 Bash。
- **full** 为默认模式，使用 Zsh。会尝试安装 LLVM、Miniconda、Oh My Zsh 和插件。实际结果取决于下载和主目录状态。

## 支持的操作系统版本

| OS 版本 | 基础镜像 | 描述 |
|---------|----------|------|
| `ubuntu2004` | Ubuntu 20.04 | Focal Fossa (LTS) |
| `ubuntu2204` | Ubuntu 22.04 | Jammy Jellyfish (LTS) - **默认** |
| `ubuntu2404` | Ubuntu 24.04 | Noble Numbat (LTS) |
| `centos7` | CentOS 7 | CentOS 7 |
| `centos8` | CentOS Stream 8 | CentOS Stream 8 |

## 脚本参数说明

你可以使用如下参数运行 `setup.sh`：

| 参数 | 说明                           |
|------|--------------------------------|
| `--name NAME` | 指定环境名，默认自动分配 SSH 端口 |
| `--list-envs` | 列出环境并刷新工作区的 `environments.log` |
| `--storage project/system` | 项目独立存储（默认）或使用系统运行时 |
| `--halt` / `--start` / `--restart` | 停止、启动或重启已有容器 |
| `-o OS_VERSION` | 指定操作系统版本（见上表） |
| `-m MODE` | 构建模式：`slim`、`minimal` 或 `full`（默认：full） |
| `-b` | 构建镜像、启动容器并显示 IP    |
| `-r` | 从本地镜像新建容器，恢复已停止的容器用 `--start`|
| `-i` | 显示 SSH 端口和可用的容器 IP                  |
| `-s` | 停止并删除容器                 |
| `-c` | 显示当前配置信息               |
| `-w, --workspace-dir DIR` | 主目录与项目代码的根目录，默认位于项目的 `workspace/` |
| `-a, --ssh-bind-address IP` | SSH 绑定地址，默认 `127.0.0.1` |
| `-P, --ssh-host-port PORT` | 宿主机 SSH 端口，未命名环境默认 `2222`，`0` 自动分配 |
| `--ssh-key FILE` / `auto` / `none` | 创建时只读挂载公钥，启动时复制到 SSH 卷 |
| `--add-ssh-key FILE` / `auto` | 给运行中的环境追加持久化登录公钥 |
| `--ssh-loginuid auto/strict` | 自动检测继承的审计 UID 或保留必需规则 |
| `--region auto/global/cn` | 切换构建源顺序 |
| `--base-image REF` | 指定唯一基础镜像，可使用私有仓库或摘要 |
| `--snapshot REF` | 将挂载目录以外的改动保存到本地镜像 |
| `--save FILE` / `--load FILE` | 导出镜像到新 tar 文件，或导入并启动 |
| `--push REF` / `--pull REF` | 发布镜像，或下载并启动 |
| `--image REF` | 指定 `-r`、`--push`、`--save` 使用的本地镜像 |
| `--privileged` / `--no-privileged` | 默认开启特权，使用 `--no-privileged` 关闭，与设备选择无关 |
| `-p, --container-runtime RUNTIME` | 选择运行时：`docker` 或 `podman` |
| `-l` | 列出可用的操作系统版本         |
| `-h` | 显示帮助信息                   |

**示例：**

```shell
# 列出可用的操作系统版本
./setup.sh -l

# 构建 Ubuntu 24.04 完整模式（默认）
./setup.sh -o ubuntu2404 -b

# 构建 CentOS 8 精简模式
./setup.sh -o centos8 -m minimal -b

# 使用默认设置构建并运行
./setup.sh

# 停止并删除容器
./setup.sh -s
```

## 构建模式对比

| 功能 | full | minimal | slim |
|---|---|---|---|
| Shell | Zsh | Bash | Bash |
| GCC、CMake 和系统 Python | 有 | 有 | 有 |
| Boost 等开发库 | 有 | 有 | 按需自行安装 |
| LLVM、Miniconda 和 Zsh 插件 | 尝试安装 | 无 | 无 |

## 完整模式功能

以下为完整模式的目标配置。请用 `--components` 核对实际工具。

### ZSH 配置
- **Oh My Zsh:** 预装了常用插件（如安装成功）
- **备选配置:** 即使 Oh My Zsh 安装失败，基本 ZSH 设置也能工作
- **助手函数:** 提供手动安装命令

### 开发工具
- **LLVM/Clang:** 完整工具链（Ubuntu 24.04 使用版本 20，其他 Ubuntu 使用版本 18），包括 clangd、lld、lldb
- **Python:** Miniconda 发行版，带 conda 包管理器
- **构建工具:** gcc、cmake、ninja、make、autotools
- **额外工具:** ripgrep、tmux、jq 等

## 助手命令（仅完整模式）

如果 Oh My Zsh 未安装，网络恢复后可以在 Zsh 中执行以下命令。

```shell
# 手动安装 Oh My Zsh
install_omz

# 安装 ZSH 插件（在 Oh My Zsh 安装完成后）
install_zsh_plugins
```

## 精简模式功能

精简模式适用于：
- 快速开发环境
- CI/CD 流水线
- 资源受限环境
- 基础编译和测试任务

包含：
- 必要构建工具（gcc、make、cmake）
- 版本控制（git）
- 文本编辑器（vim）
- 基础工具（curl、wget、ssh）

## 个性化定制

- 你可以根据开发需求自定义 `Dockerfile`，添加额外软件包或配置。
- Docker 和 Podman 共用 `Dockerfile` 和 `scripts/container/`。构建时由 `configure-sources.sh` 配置软件源，再按发行版选择 `ubuntu-packages.sh` 或 `centos-packages.sh` 安装工具并清理软件包缓存。Full 模式额外安装 Zsh 和 LLVM。容器启动时由 `entrypoint.sh` 处理用户映射并启动 SSH。
- `setup.sh` 在宿主机上加载 `scripts/runtime.sh`，负责启动独立 Docker 服务或为本地 Podman 指定存储目录。用户代理工具保留在 `scripts/set_proxy.sh`。

## 参考链接
- [Docker 官方文档](https://docs.docker.com/)
- [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-docker)
- [Oh My Zsh](https://ohmyz.sh/)
- [参考仓库](https://github.com/zhiqiangzz/docker-dev.git)
