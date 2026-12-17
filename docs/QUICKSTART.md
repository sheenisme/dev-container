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
# Look up the actual port, login and password reset commands.
cat workspace/environments.log
# Example for port 2222
ssh -p 2222 sheen@127.0.0.1
```

Both the user home and project code persist under the repository’s `workspace/`. Runtime data lives in `.runtime/`. Use `./setup.sh -c` to preview paths.

Use `-m slim` for a smaller base toolset. Use `--components` to verify optional Full tools.

[Compare the three build modes](reference.md#build-mode-comparison)

### Common commands

Reuse the runtime, storage, OS, mode and name from creation. These examples use the defaults.

```bash
./setup.sh --list-envs   # List environments and refresh the log
./setup.sh -i            # Show the SSH port
./setup.sh --halt        # Stop and keep the container
./setup.sh --start       # Resume the environment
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
# 查看实际端口、登录和改密命令
cat workspace/environments.log
# 仅在上面的端口是 2222 时使用此示例
ssh -p 2222 sheen@127.0.0.1
```

主目录和项目代码都会保存在仓库内的 `workspace/`。运行时数据保存在 `.runtime/`，运行 `./setup.sh -c` 可查看路径。

用 `-m slim` 选择基础工具集。用 `--components` 检查 Full 的实际安装情况。

[对比三种构建模式](reference.zh-CN.md#构建模式对比)

### 常用命令

沿用创建时的运行时、存储、系统、模式和环境名称。以下示例使用默认配置。

```bash
./setup.sh --list-envs   # 列出环境并刷新日志
./setup.sh -i            # 查询 SSH 端口
./setup.sh --halt        # 停止并保留容器
./setup.sh --start       # 恢复运行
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
- [Documentation index](README.md) - Detailed guides
- [EXAMPLES.md](EXAMPLES.md) - More examples
- [文档目录](README.md) - 中文分主题指南
