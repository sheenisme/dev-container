🚀 **Welcome to the Development Container Environment project!**  
This repository provides a highly customizable development container environment with Podman-first defaults, Docker compatibility, and convenient scripts for building and managing development containers.  
**We welcome everyone to contribute, improve, and keep this project up to date together!**

🚀 **欢迎来到开发用容器环境项目！**  
本仓库提供了高度可定制的开发容器环境，默认优先使用 Podman，同时兼容 Docker，并内置了便捷脚本用于构建和管理开发容器。  
**欢迎大家共同参与、完善和持续更新本项目！**

[🇬🇧 English](README.md) | [🇨🇳 中文](README.zh-CN.md)

---

# 🐳 开发用容器环境

一个定制化的开发容器环境，预装了常用开发工具，设计为易于设置、适合 Podman 和 Docker 两种工作流，并保持高可用性。

**📚 文档导航：**
- [快速入门指南](docs/QUICKSTART.md) - 3步快速开始
- [配置示例](docs/EXAMPLES.md) - 详细配置示例

---

## 📦 前置条件

- 默认优先使用 Podman
- Docker 作为兼容备选方案，也支持显式指定
- Podman 场景下，需要可用的 podman/rootless 配置
- Docker 场景下，当前用户需加入 docker 用户组或具备 root 权限

### 运行时行为

- 默认运行时优先级：`podman` → `docker`
- 默认挂载工作目录：
  - Docker：`/home/$(whoami)/workspace`
  - Podman：`/var/lib/podman/$(whoami)/mounts/workspace`
- 也可以通过 `WORKSPACE_DIR` 覆盖，或使用 `-p` 显式指定运行时

### Docker 与 Podman 对比

| 运行时 | 默认行为 | 典型用途 |
|--------|----------|----------|
| Podman | 默认优先 | 无根容器开发、Linux 现代工作流 |
| Docker | 兼容支持 | 传统 Docker 开发环境 |

---

## 🚀 快速开始

最简单的方式是使用提供的 setup 脚本：

```shell
# 赋予脚本可执行权限
chmod +x setup.sh

# 使用默认设置运行（Ubuntu 22.04，完整模式）
# 默认优先使用 Podman
./setup.sh

# 显式强制使用 Podman
CONTAINER_RUNTIME=podman ./setup.sh

# 需要时显式使用 Docker
CONTAINER_RUNTIME=docker ./setup.sh

# 或者指定操作系统版本和构建模式
./setup.sh -o ubuntu2404 -m full       # Ubuntu 24.04，完整模式
./setup.sh -o ubuntu2004 -m minimal    # Ubuntu 20.04，精简模式
./setup.sh -o centos8 -m full          # CentOS Stream 8，完整模式
./setup.sh -p podman -o ubuntu2204 -b
```

### 构建模式

项目支持两种构建模式：

- **full（完整模式）**（默认）：包含所有开发工具
  - LLVM/Clang 工具链（版本 18）
  - ZSH 搭配 Oh My Zsh 及插件
  - Miniconda Python 发行版
  - 完整的开发环境

- **minimal（精简模式）**：轻量级安装
  - 仅包含必要工具（gcc、git、vim 等）
  - Bash shell（不安装 ZSH）
  - 不包含 LLVM/Clang
  - 不包含 Miniconda
  - 构建时间更快，镜像体积更小

### 支持的操作系统版本

| OS 版本 | 基础镜像 | 描述 |
|---------|----------|------|
| `ubuntu2004` | Ubuntu 20.04 | Focal Fossa (LTS) |
| `ubuntu2204` | Ubuntu 22.04 | Jammy Jellyfish (LTS) - **默认** |
| `ubuntu2404` | Ubuntu 24.04 | Noble Numbat (LTS) |
| `centos7` | CentOS 7 | CentOS 7 |
| `centos8` | CentOS Stream 8 | CentOS Stream 8 |

### 脚本参数说明

你可以使用如下参数运行 `setup.sh`：

| 参数 | 说明                           |
|------|--------------------------------|
| `-o OS_VERSION` | 指定操作系统版本（见上表） |
| `-m MODE` | 构建模式：`minimal` 或 `full`（默认：full） |
| `-b` | 构建镜像、启动容器并显示 IP    |
| `-r` | 仅启动容器并显示 IP（跳过构建）|
| `-i` | 仅显示容器 IP                  |
| `-s` | 停止并删除容器                 |
| `-c` | 显示当前配置信息               |
| `-p RUNTIME` | 选择运行时：`docker` 或 `podman` |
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

### 环境变量

- 可通过设置 `HTTP_PROXY` 和 `HTTPS_PROXY` 环境变量为构建和运行配置代理。
- 可通过 `CONTAINER_RUNTIME` 设为 `docker` 或 `podman` 覆盖自动检测。
- 可通过 `WORKSPACE_DIR` 覆盖默认宿主机工作区挂载目录。
- 可通过 `SSH_BIND_ADDRESS` 设置 SSH 端口转发的宿主机绑定地址（默认：`127.0.0.1`）。
- 可通过 `SSH_HOST_PORT` 设置 SSH 转发端口（默认：`2222`，设为 `0` 表示自动分配空闲端口）。

## ⚠️ 注意

> **默认容器用户密码为 `123456`。**  
> 你可以在构建/运行容器前，编辑 `setup.sh` 顶部的变量，自定义容器用户名、密码、镜像名、容器名等参数。

> **通过跳板机（宿主机）SSH 访问容器：**
>
> 对于 Podman，推荐使用以下代理方式通过跳板机访问容器，配置如下：
>
> 示例 SSH 配置：
>
> ```ssh-config
> Host dev-container
>     HostName <container_ip>
>     User sheen
>     Port 2222
>     ProxyCommand cyclab-server
>
> Host cyclab-server
>     HostName <jump_host_ip>
>     User <your_jump_host_user>
>     Port 22
> ```
>
> - `<container_ip>` 替换为你的容器 IP。
> - `<jump_host_ip>` 和 `<your_jump_host_user>` 替换为跳板机的 IP 和用户名。
> - 保存后，可直接连接：
>
> ```shell
> ssh dev-container
> ```
>
> Docker 仍然支持常规的直接连接或 `ProxyJump` 方案，但本项目默认推荐使用 Podman 方式。

---

## 🏗️ 容器细节

- **默认容器用户：** `sheen`
- **默认密码：** `123456`
- **工作区挂载：** 宿主机 `~/workspace/dev_<os_version>_<mode>_<username>` 挂载到容器 `/home/sheen/workspace`
  - 示例：Ubuntu 22.04 完整模式下为 `~/workspace/dev_ubuntu2204_full_sheen`
- **容器命名：** 容器名称基于操作系统版本和构建模式
  - 格式：`dev_<os_version>_<mode>_<username>`
  - 示例：`dev_ubuntu2204_full_sheen`
- **SSH 支持：** 容器暴露 22 端口，可通过 SSH 访问
- **GPU 支持：** 如检测到 NVIDIA runtime 自动启用 GPU
- **Shell：** ZSH（完整模式）或 Bash（精简模式）

---

## 🛠️ 常用命令

### 容器管理

```shell
# Podman 流程（默认）
podman ps --filter "label=user=$container_user_name"
podman start $container_name
podman stop $container_name
podman exec -it $container_name zsh
podman logs $container_name
podman rm -f $container_name

# Docker 流程（可选，显式指定运行时）
docker ps --filter "label=user=$container_user_name"
docker start $container_name
docker stop $container_name
docker exec -it $container_name zsh
docker logs $container_name
docker rm -f $container_name
```

### SSH 连接

```shell
# 查询连接信息（优先显示 IP，同时输出 SSH 端口转发信息）
./setup.sh -i

# Podman 直连 IP 示例（当 IP 可用时）
container_ip=$(podman inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $container_name)
echo "容器 IP: $container_ip"
echo "SSH 连接命令: ssh -o ProxyCommand='ssh cyclab-server \"podman unshare --rootless-netns nc %h %p\"' $container_user_name@$container_ip"

# Podman 端口转发示例（IP 不可用时推荐）
forwarded_port=$(podman port $container_name 22/tcp | head -n1 | awk -F: '{print $NF}')
echo "SSH 连接命令: ssh -p $forwarded_port $container_user_name@127.0.0.1"

# Docker SSH 示例
container_ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $container_name)
echo "SSH 连接命令: ssh $container_user_name@$container_ip"
```

在很多 rootless Podman 环境中，容器直连 IP 可能不可见，这时请使用端口转发方式访问 SSH。

### 文件传输

```shell
# 从主机复制文件到容器
docker cp /path/to/local/file $container_name:/home/$container_user_name/

# 从容器复制文件到主机
docker cp $container_name:/home/$container_user_name/file /path/to/local/
```

---

## 🌐 代理配置

项目提供了代理管理脚本：

```shell
cd scripts
./set_proxy.sh -s [PROXY_URL]   # 设置代理（不指定则用默认）
./set_proxy.sh -u               # 取消代理
./set_proxy.sh -t               # 测试代理连通性
./set_proxy.sh -st              # 显示当前代理状态
./set_proxy.sh -h               # 显示帮助
```

- 脚本会自动为 `git`、`npm`、`pip`、`conda` 配置代理（如已安装）。

---

## 🧩 ZSH 和开发工具

### 构建模式对比

| 功能 | 完整模式 | 精简模式 |
|------|----------|----------|
| Shell | ZSH + Oh My Zsh | Bash |
| LLVM/Clang | ✅ 版本 18 | ❌ |
| Python 发行版 | Miniconda | 系统 Python 3 |
| 开发工具 | 完整套装 | 仅必要工具（gcc、git、cmake） |
| 镜像大小 | 较大（~2-3GB） | 较小（~800MB-1GB） |
| 构建时间 | 较长（~10-15分钟） | 较快（~5-8分钟） |

### 完整模式功能

完整模式容器包含：

#### ZSH 配置
- **Oh My Zsh:** 预装了常用插件（如安装成功）
- **备选配置:** 即使 Oh My Zsh 安装失败，基本 ZSH 设置也能工作
- **助手函数:** 提供手动安装命令

#### 开发工具
- **LLVM/Clang:** 完整工具链（版本 18），包括 clangd、lld、lldb
- **Python:** Miniconda 发行版，带 conda 包管理器
- **构建工具:** gcc、cmake、ninja、make、autotools
- **额外工具:** ripgrep、tmux、jq 等

### 助手命令（仅完整模式）

如果 Oh My Zsh 未安装（登录时会看到提示信息），你可以使用以下命令：

```shell
# 手动安装 Oh My Zsh
install_omz

# 安装 ZSH 插件（在 Oh My Zsh 安装完成后）
install_zsh_plugins
```

### 精简模式功能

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

---

## 🧩 常见问题排查

### 常见问题

1. **Docker 权限问题**
   - 确保当前用户已加入 docker 组：`sudo usermod -aG docker $USER`
   - 注销并重新登录以生效

2. **网络连接问题**
   - 容器无法联网时，请尝试设置 HTTP/HTTPS 代理
   - 使用代理脚本或直接设置环境变量
   - 如果网络连接有问题，Oh My Zsh 和插件可能无法安装，但容器仍可正常工作

3. **容器启动失败**
   - 查看容器日志：`docker logs $container_name`
   - 如尝试使用 GPU，请检查 GPU 支持：`docker info | grep -i runtime`

4. **SSH 权限问题**
   - SSH 登录后如遇权限问题：
     1. 先通过终端进入容器：`docker exec -it $container_name zsh`
     2. 使用 sudo 修改 SSH 目录权限：`sudo chmod -R 700 /home/$container_user_name/.ssh`

5. **ZSH 配置问题**
   - 如 Oh My Zsh 未正确安装，使用 `install_omz` 助手函数
   - 如插件不工作，使用 `install_zsh_plugins` 函数
   - 安装插件后记得重启 shell

---

## 🎨 个性化定制

- 你可以根据开发需求自定义 `Dockerfile`，添加额外软件包或配置。
- `scripts/` 目录下的脚本可扩展自动化流程。

---

## 📚 参考链接
- [Docker 官方文档](https://docs.docker.com/)
- [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-docker)
- [Oh My Zsh](https://ohmyz.sh/)
- [参考仓库](https://github.com/zhiqiangzz/docker-dev.git)

---

## 📝 更新日志

- **2026-01-29**：(V0.2.0) 增加多操作系统支持和构建模式
  - 支持 Ubuntu 20.04、22.04、24.04
  - 支持 CentOS 7、Stream 8
  - 两种构建模式：精简模式和完整模式
  - 通过命令行参数灵活配置
- **2025-05-30**：(V0.1.1) 修复工作区挂载问题并增强 ZSH 配置的可靠性
- **2025-05-29**：(V0.1.0) 首次发布
