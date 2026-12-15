# dev-container 配置示例 / Configuration Examples

## 快速开始示例 / Quick Start Examples

### 1. 默认配置（推荐） / Default Configuration (Recommended)
```bash
# Ubuntu 22.04 + 完整模式 / Ubuntu 22.04 + Full mode
./setup.sh
```

### 2. 不同操作系统版本 / Different OS Versions

#### Ubuntu 20.04（精简模式） / Ubuntu 20.04 (Minimal)
```bash
./setup.sh -o ubuntu2004 -m minimal -b
```

#### Ubuntu 24.04（完整模式） / Ubuntu 24.04 (Full)
```bash
./setup.sh -o ubuntu2404 -m full -b
```

#### CentOS 7（完整模式） / CentOS 7 (Full)
```bash
./setup.sh -o centos7 -m full -b
```

#### CentOS Stream 8（精简模式） / CentOS Stream 8 (Minimal)
```bash
./setup.sh -o centos8 -m minimal -b
```

### 3. 构建模式对比 / Build Mode Comparison

#### 完整模式（full）- 适合完整开发 / Full Mode - For Complete Development
```bash
./setup.sh -m full -b
```
- 包含 LLVM/Clang / Includes LLVM/Clang
- ZSH + Oh My Zsh
- Miniconda
- 所有开发工具 / All development tools
- 镜像大小：~2-3GB / Image size: ~2-3GB
- 构建时间：~10-15分钟 / Build time: ~10-15 minutes

#### 精简模式（minimal）- 适合快速开发/CI / Minimal Mode - For Quick Development/CI
```bash
./setup.sh -m minimal -b
```
- 基础开发工具（gcc、git、cmake） / Basic dev tools (gcc, git, cmake)
- Bash shell
- 无 LLVM/Clang / No LLVM/Clang
- 无 Miniconda / No Miniconda
- 镜像大小：~800MB-1GB / Image size: ~800MB-1GB
- 构建时间：~5-8分钟 / Build time: ~5-8 minutes

### 4. 常用操作 / Common Operations

```bash
# 列出可用的 OS 版本 / List available OS versions
./setup.sh -l

# 查看当前配置 / View current configuration
./setup.sh -c

# 仅运行容器（不重新构建） / Run container only (without rebuilding)
./setup.sh -r

# 查询容器 IP / Query container IP
./setup.sh -i

# 停止并删除容器 / Stop and remove container
./setup.sh -s
```

### 5. 代理配置 / Proxy Configuration

```bash
# 构建时使用代理 / Use proxy during build
export HTTP_PROXY="http://proxy.example.com:8080"
export HTTPS_PROXY="http://proxy.example.com:8080"
./setup.sh -b

# 或者在容器内配置代理 / Or configure proxy inside container
./setup.sh -p docker --engine exec -it dev_ubuntu2204_full_sheen bash
cd ~/scripts
./set_proxy.sh -s http://proxy.example.com:8080
```

### 6. 多容器管理 / Multi-Container Management

你可以同时运行不同配置的容器： / You can run containers with different configurations simultaneously:

```bash
# 构建 Ubuntu 22.04 完整模式 / Build Ubuntu 22.04 full mode
./setup.sh -o ubuntu2204 -m full -b
# 容器名 / Container name: dev_ubuntu2204_full_sheen

# 构建 Ubuntu 22.04 精简模式 / Build Ubuntu 22.04 minimal mode
./setup.sh -o ubuntu2204 -m minimal -b
# 容器名 / Container name: dev_ubuntu2204_minimal_sheen

# 构建 CentOS 8 完整模式 / Build CentOS 8 full mode
./setup.sh -o centos8 -m full -b
# 容器名 / Container name: dev_centos8_full_sheen
```

每个配置会创建独立的镜像和容器,互不冲突。 / Each configuration creates independent images and containers without conflicts.

### 7. 工作区目录结构 / Workspace Directory Structure

```
dev-container/
├── setup.sh
├── .runtime/                         # 镜像、缓存和容器层 / Images, cache and layers
└── workspace/
    ├── homes/
    │   └── dev_ubuntu2404_full_sheen/   # /home/sheen
    │       ├── .ssh/
    │       ├── .vscode-server/
    │       └── miniconda3/
    ├── dev_ubuntu2404_full_sheen/       # /home/sheen/workspace
    └── dev_ubuntu2204_minimal_sheen/    # 另一环境的代码 / Another environment’s code
```

```bash
# 只预览挂载路径 / Preview both mounts
./setup.sh -p docker -o ubuntu2404 -m full -c
# 也可将整个环境的主目录和代码放在另一块盘 / Override the root for both mounts
./setup.sh -p docker -o ubuntu2404 -m full -w /data/dev
```

首次启动时复制镜像自带的主目录，之后不会覆盖已有内容。旧版容器中未挂载的文件需要在替换容器前备份。旧项目代码可通过指定之前的 `-w` 继续使用。

The first start seeds the home from the image. Later runs preserve existing contents. Before replacing an older container, back up its unmounted files. Use the previous `-w` root to keep existing code.

### 8. 实际应用场景 / Real-World Use Cases

#### 场景 1：C++ 开发（推荐完整模式） / Scenario 1: C++ Development (Full Mode Recommended)
```bash
./setup.sh -o ubuntu2204 -m full -b
# 使用 LLVM/Clang 进行现代 C++ 开发 / Use LLVM/Clang for modern C++ development
```

#### 场景 2：Python 数据科学（推荐完整模式） / Scenario 2: Python Data Science (Full Mode Recommended)
```bash
./setup.sh -o ubuntu2404 -m full -b
# 使用 Miniconda 管理 Python 环境 / Use Miniconda to manage Python environments
```

#### 场景 3：CI/CD 流水线（推荐精简模式） / Scenario 3: CI/CD Pipeline (Minimal Mode Recommended)
```bash
./setup.sh -o ubuntu2204 -m minimal -b
# 快速构建，体积小，适合 CI/CD / Fast build, small size, suitable for CI/CD
```

#### 场景 4：传统企业环境（CentOS） / Scenario 4: Traditional Enterprise Environment (CentOS)
```bash
./setup.sh -o centos7 -m full -b
# 兼容企业级 CentOS 环境 / Compatible with enterprise CentOS environments
```

### 9. SSH 连接 / SSH Connection

```bash
# 获取容器 IP / Get container IP
./setup.sh -i

# 默认镜像没有共享密码 / There is no shared password
./setup.sh -p docker --engine exec -it dev_ubuntu2204_full_sheen passwd sheen
ssh -p 2222 sheen@127.0.0.1
```

<a id="migration"></a>
### 10. 迁移开发环境 / Migrate a development environment

源机器使用以下命令。快照可保留挂载目录以外的改动，例如在 `/opt` 安装的软件。请先检查密钥、令牌、密码哈希和历史记录，快照可能包含这些内容。

Use a snapshot for changes outside the mounts, such as tools installed in `/opt`. Check for secrets, password hashes and shell history before committing it.

```bash
# A. 构建并自定义 / Build and customize
./setup.sh -p docker -w /data/us -o ubuntu2404 -m full --region auto
./setup.sh -p docker -o ubuntu2404 --snapshot localhost/dev-personal:v1

# B1. 发布快照 / Publish to a private registry after docker login
./setup.sh -p docker --image localhost/dev-personal:v1 --push registry.example.com/team/dev:v1

# B2. 或者保存为单镜像归档 / Alternatively, create a single-image archive
./setup.sh -p docker --image localhost/dev-personal:v1 --save dev-v1.tar
```

目标机器使用以下方式之一。若使用归档，请先复制文件。使用同一版本的脚本和兼容的 CPU 架构。使用 Podman 时将 `-p docker` 换为 `-p podman`。

Use one of the following on a compatible CPU with this version of the script. Copy the archive first for offline use. Substitute `-p podman` for Podman.

```bash
# C1. 下载并启动 / Pull and start
./setup.sh -p docker -w /mnt/sg --pull registry.example.com/team/dev:v1

# C2. 离线恢复并启动 / Load and start offline
./setup.sh -p docker -w /mnt/sg --load dev-v1.tar

# D. 以后可直接复用本地副本 / Reuse the downloaded image locally after C1
./setup.sh -p docker -w /mnt/sg -r --image registry.example.com/team/dev:v1
```

- 容器中的 `/home/sheen/workspace` 映射至 `/mnt/sg/dev_ubuntu2404_full_sheen`。主目录映射至 `/mnt/sg/homes/dev_ubuntu2404_full_sheen`。需单独同步项目和所需的个人配置。请勿将私钥发布到仓库。Rootless Podman 将宿主机用户映射至容器内的 1000:1000。普通 Docker 用户启动时根据宿主机调整 UID/GID。宿主机为 root 时，容器用户使用 1000:1000，仅对新建目录设置归属。现有目录需确保用户有写权限。
- Sync selected home files privately to `/mnt/sg/homes/dev_ubuntu2404_full_sheen` and code to `/mnt/sg/dev_ubuntu2404_full_sheen`. The container mounts it at `/home/sheen/workspace`. The user adapts to host IDs at startup. For root hosts, sheen uses 1000:1000. Only new directories change ownership. Ensure existing directories are writable.
- 直接分享构建镜像时，跳过快照并将 B 步的 `--image localhost/dev-personal:v1` 换成 `-o ubuntu2404 -m full`。镜像标签由新版脚本写入，旧镜像需先重新构建。
- To share the original build, skip the snapshot and replace `--image localhost/dev-personal:v1` in step B with `-o ubuntu2404 -m full`. Rebuild older images once to add the required labels.

## 支持的操作系统版本详情 / Supported OS Version Details

| OS 版本 / OS Version | 支持的构建模式 / Supported Build Modes | 特殊说明 / Notes |
|---------|---------------|---------|
| ubuntu2004 | minimal, full | LTS 长期支持 / LTS long-term support |
| ubuntu2204 | minimal, full | 默认版本，LTS / Default version, LTS |
| ubuntu2404 | minimal, full | 最新 LTS / Latest LTS |
| centos7 | minimal, full | 企业级稳定版 / Enterprise stable version |
| centos8 | minimal, full | CentOS Stream |

## 注意事项 / Important Notes

1. **精简模式限制 / Minimal Mode Limitations**：
   - 不支持 LLVM/Clang / No LLVM/Clang support
   - 不支持 ZSH（使用 Bash） / No ZSH support (uses Bash)
   - 不包含 Miniconda / Does not include Miniconda

2. **CentOS 特殊说明 / CentOS Special Notes**：
   - CentOS 7 使用归档源 / CentOS 7 uses vault repositories
   - CentOS 8 使用 CentOS Stream 8 / CentOS 8 uses CentOS Stream 8
   - 某些包名可能与 Ubuntu 不同 / Some package names may differ from Ubuntu

3. **镜像和容器命名 / Image and Container Naming**：
   - 镜像名 / Image name：`dev_<os_version>_<mode>_<host_user>`
   - 容器名 / Container name：`dev_<os_version>_<mode>_<container_user>`

4. **多版本共存 / Multi-Version Coexistence**：
   - 不同配置的容器可以同时运行 / Containers with different configurations can run simultaneously
   - 每个容器有独立的工作区目录 / Each container has its own workspace directory
   - 注意不要混淆不同容器的配置 / Be careful not to confuse configurations of different containers
