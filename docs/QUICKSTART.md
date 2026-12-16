# 快速入门指南 (Quick Start Guide)

[🇬🇧 English](#english) | [🇨🇳 中文](#中文)

---

## English

### Prerequisites
- Podman preferred by default
- Docker supported as fallback or explicit runtime
- For Podman: working local Podman setup
- Project Docker needs Linux root and local dockerd. It uses host networking.

### Quick Start (3 Steps)

#### 1. Clone and Navigate
```bash
git clone https://github.com/sheenisme/dev-container.git
cd dev-container
chmod +x setup.sh
```

#### 2. Build and Run (Choose One)

Preview with `./setup.sh -c`. New containers default to privileged mode, including on CPU-only hosts. Use trusted images only. CANN, NVIDIA and a unique valid public key in `~/.ssh/*.pub` are detected automatically. To disable these defaults pass `--no-privileged --ascend none --cann none --gpu none --ssh-key none`.

**Default (Ubuntu 22.04, Full Mode - Recommended)**
```bash
./setup.sh
```

**Ubuntu 24.04, Full Mode**
```bash
./setup.sh -o ubuntu2404 -m full -p docker -P 2222
```

**Ubuntu 22.04, Minimal Mode (Faster)**
```bash
./setup.sh -o ubuntu2204 -m minimal
```

**CentOS 8, Full Mode**
```bash
./setup.sh -o centos8 -m full
```

#### 3. Connect via SSH
```bash
# Optional password for sudo or login without a key.
# For Docker replace podman with docker.
# ./setup.sh -p podman --engine exec -it dev_ubuntu2204_full_sheen passwd sheen
ssh -p 2222 sheen@127.0.0.1
```

Both the user home and project code persist under the repository’s `workspace/`. Runtime data lives in `.runtime/`. Use `./setup.sh -c` to preview paths.

Use `-m slim` for a smaller base toolset. Use `--components` to verify optional Full tools.

### What's the Difference?

| Feature | Full Mode | Minimal Mode |
|---------|-----------|--------------|
| **Shell** | ZSH + Oh My Zsh | Bash |
| **LLVM/Clang** | ✅ Ubuntu 24.04 v20, 20.04/22.04 v18 | ❌ |
| **Python** | Miniconda (optional) | System Python3 |
| **Use Case** | Full development | Quick dev/CI |

### Common Commands

```bash
# List available OS versions
./setup.sh -l

# Show current config
./setup.sh -c

# Stop and remove container
./setup.sh -s

# Get container IP only
./setup.sh -i

# Start a stopped container
./setup.sh --start
```

### Need Help?
```bash
./setup.sh -h
```

---

## 中文

### 前置条件
- 默认优先使用 Podman
- Docker 兼容支持，可按需显式指定
- Podman 场景需具备可用的 本机 Podman 配置
- 独立 Docker 需要 Linux root 权限和本机 dockerd，使用宿主机网络。

### 快速开始（3 步）

#### 1. 克隆并进入目录
```bash
git clone https://github.com/sheenisme/dev-container.git
cd dev-container
chmod +x setup.sh
```

#### 2. 构建并运行（选择一个）

先用 `./setup.sh -c` 预览。新建容器默认开启特权，包括纯 CPU 环境。仅使用可信镜像。脚本自动检测 Ascend、CANN、NVIDIA 和 `~/.ssh/*.pub` 中的唯一有效公钥。可传 `--no-privileged --ascend none --cann none --gpu none --ssh-key none` 全部关闭。

**默认配置（Ubuntu 22.04，完整模式 - 推荐）**
```bash
./setup.sh
```

**Ubuntu 24.04，完整模式**
```bash
./setup.sh -o ubuntu2404 -m full -p docker -P 2222
```

**Ubuntu 22.04，精简模式（更快）**
```bash
./setup.sh -o ubuntu2204 -m minimal
```

**CentOS 8，完整模式**
```bash
./setup.sh -o centos8 -m full
```

#### 3. 通过 SSH 连接
```bash
# 可选，为 sudo 或无密钥登录设置密码。
# 使用 Docker 时将 podman 换为 docker。
# ./setup.sh -p podman --engine exec -it dev_ubuntu2204_full_sheen passwd sheen
ssh -p 2222 sheen@127.0.0.1
```

主目录和项目代码都会保存在仓库内的 `workspace/`。运行时数据保存在 `.runtime/`，运行 `./setup.sh -c` 可查看路径。

用 `-m slim` 选择基础工具集。用 `--components` 检查 Full 的实际安装情况。

### 有什么区别？

| 功能 | 完整模式 | 精简模式 |
|------|----------|----------|
| **Shell** | ZSH + Oh My Zsh | Bash |
| **LLVM/Clang** | ✅ Ubuntu 24.04 v20, 20.04/22.04 v18 版本 | ❌ |
| **Python** | Miniconda (optional) | 系统 Python3 |
| **使用场景** | 完整开发 | 快速开发/CI |

### 常用命令

```bash
# 列出可用的操作系统版本
./setup.sh -l

# 显示当前配置
./setup.sh -c

# 停止并删除容器
./setup.sh -s

# 仅获取容器 IP
./setup.sh -i

# 启动已停止的容器
./setup.sh --start
```

### 需要帮助？
```bash
./setup.sh -h
```

---

## Troubleshooting / 故障排除

### Permission Denied
```bash
# Non-root Linux with local Podman / 非 root 用户可使用本机 Podman
./setup.sh -p podman --engine info
```

### Container Already Exists
```bash
# Keep the old environment and choose a new name
./setup.sh --name another
```

### Network Issues
```bash
# Set proxy if needed
export HTTP_PROXY="http://proxy:8080"
export HTTPS_PROXY="http://proxy:8080"
./setup.sh
```

---

For detailed documentation, see:
- [README.md](../README.md) - Full documentation
- [EXAMPLES.md](EXAMPLES.md) - More examples
- [README.zh-CN.md](../README.zh-CN.md) - 完整中文文档
