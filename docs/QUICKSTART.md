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
# Set a password on the default container or start with --ssh-key FILE.
# For Docker replace podman with docker.
./setup.sh -p podman --engine exec -it dev_ubuntu2204_full_sheen passwd sheen
ssh -p 2222 sheen@127.0.0.1
```

Both the user home and project code persist under the repository’s `workspace/`. Runtime data lives in `.runtime/`. Use `./setup.sh -c` to preview paths.

### What's the Difference?

| Feature | Full Mode | Minimal Mode |
|---------|-----------|--------------|
| **Shell** | ZSH + Oh My Zsh | Bash |
| **LLVM/Clang** | ✅ Ubuntu 24.04 v20, 20.04/22.04 v18 | ❌ |
| **Python** | Miniconda | System Python3 |
| **Build Time** | ~10-15 min | ~5-8 min |
| **Image Size** | ~3–6 GB | ~1.5–3 GB |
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

# Run existing container (no rebuild)
./setup.sh -r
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
# 为默认容器设置密码，或在启动时传入 --ssh-key 公钥文件路径。
# 使用 Docker 时将 podman 换为 docker。
./setup.sh -p podman --engine exec -it dev_ubuntu2204_full_sheen passwd sheen
ssh -p 2222 sheen@127.0.0.1
```

主目录和项目代码都会保存在仓库内的 `workspace/`。运行时数据保存在 `.runtime/`，运行 `./setup.sh -c` 可查看路径。

### 有什么区别？

| 功能 | 完整模式 | 精简模式 |
|------|----------|----------|
| **Shell** | ZSH + Oh My Zsh | Bash |
| **LLVM/Clang** | ✅ Ubuntu 24.04 v20, 20.04/22.04 v18 版本 | ❌ |
| **Python** | Miniconda | 系统 Python3 |
| **构建时间** | ~10-15 分钟 | ~5-8 分钟 |
| **镜像大小** | ~3–6 GB | ~1.5–3 GB |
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

# 运行已存在的容器（不重新构建）
./setup.sh -r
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
# Remove old container first
./setup.sh -s
# Then build again
./setup.sh -b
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
