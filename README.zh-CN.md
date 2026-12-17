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
- Linux 上的 rootless Podman 将当前宿主机用户映射为容器内的 `sheen` (1000:1000)。在挂载目录中创建的文件归当前宿主机用户所有。
- 项目独立 Docker 需要 Linux、root 权限和本机安装的 `dockerd`。普通用户可用本地 Podman。

### 用 `dc` 管理项目 Docker

[V2.3.1 更新说明](docs/releases/V2.3.1.md)

在仓库根目录可选安装 `dc`。它会在 `~/.local/bin` 创建指向当前仓库的链接。把该目录加入 PATH，移除旧的同名 Shell 函数。也可以直接运行 `./scripts/dc`。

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

在 Bash 或 Zsh 中运行 `source <(dc completion bash)` 或 `source <(dc completion zsh)` 启用补全。默认选择项目 Docker，沿用创建时的存储和工作区参数。`stop` 保留容器。管理命令检查归属，`dc engine CMD` 和直接转发的命令（包括 logs）绕过归属检查。

### 设备、诊断与构建模式

```bash
./setup.sh -p docker --doctor
./setup.sh -p docker --name npu -o ubuntu2404 -m slim
./setup.sh -p docker --name npu --check-cann
./setup.sh -p docker --name npu --check-ascend
./setup.sh -p docker --name custom -m slim --device /dev/dri/renderD128
./setup.sh -p docker --name npu --save npu.tar
```

- 新建或替换容器时默认检测 Ascend、CANN、NVIDIA 及宿主机公钥。先用 `-c` 查看本地检测结果。已有容器的启动、重启和查询不会改变其配置。
- **新建容器默认开启特权模式，适用于 NVIDIA GPU、Ascend NPU 和纯 CPU 环境。** 仅使用可信镜像。用 `--no-privileged` 关闭特权。`--ascend none` 和 `--gpu none` 仅关闭相应设备配置，特权 Docker 仍可访问全部宿主机设备。
- `--ascend-runtime auto` 在特权 Docker 下手动挂载只读驱动库，在非特权 Docker 下优先使用已注册的 `ascend` 运行时。可指定 `native` 或 `manual`。项目 Docker 新启动时注册已安装的官方运行时。
- `--cann auto` 自动只读挂载可用的宿主机 `/usr/local/Ascend/ascend-toolkit`，无卡时也可编译。`--cann host` 要求工具包存在，`--cann none` 跳过挂载。使用 `--device` 可额外挂载本机设备节点。
- 登录 Shell 自动加载 CANN 环境。普通 `docker exec` 中可手动运行 `source /usr/local/Ascend/ascend-toolkit/set_env.sh`。PyTorch、torch_npu 等框架需另行安装。
- `dc check-cann npu` 在容器中以 sheen 编译和链接 [ACLNN 示例](tests/ascend-add.cpp)。`dc check-ascend npu` 还会在容器逻辑卡 0 上执行向量加法并校验结果 6、8、10、12。只有后者成功才证明可以计算。若遇到驱动错误 87 或 -8020，请核对[华为设备占用排查说明](https://www.hiascend.com/document/caselibrary/detail/topic_0000002238354198)，联系管理员确认设备分配。
- `--check-ascend` 和兼容别名 `--check-ascend-root` 以容器 root 执行，只用于可信环境。`--check-ascend-user` 以开发用户 `sheen` 执行相同计算，不自动提权。组件报告和 `--check-cann` 也使用 `sheen`。加入 sudo 组允许通过 sudo 执行管理员命令，普通登录会话仍使用个人 UID。
- `--doctor` 离线检查，添加 `--check-network` 才会访问外部站点。命名环境的 `--save` 和 `--push` 会核对原镜像。标签已变时请用 `--image REF` 显式指定。
- `slim` 保留 SSH、Git、GCC/G++、CMake、Make 和系统 Python。minimal 仍包含扩展开发库。Full 默认尽力安装可选工具。用 `--strict-tools` 要求构建时组件检查通过。新版运行中容器用 `--components` 查看实际结果，`--repair-tools` 联网重试缺失的 Full 主目录工具。系统工具缺失时重建镜像。已有主目录会覆盖镜像内的用户配置。

### 运行时行为

- 默认运行时优先级：`podman` → `docker`
- Docker 和 Podman 均默认使用 `setup.sh` 同级的 `workspace/`，与启动命令时所在的目录无关。用 `-w DIR` 更改根目录，`-c` 查看实际路径。

以 `./setup.sh -p docker -o ubuntu2404 -m full` 为例：

| 项目下的宿主机路径 | 容器内路径 | 内容 |
|---|---|---|
| `workspace/homes/dev_ubuntu2404_full_sheen/` | `/home/sheen` | 用户配置、`.ssh`、`.vscode-server`、Miniconda、缓存等 |
| `workspace/dev_ubuntu2404_full_sheen/` | `/home/sheen/workspace` | 项目代码，保留原有的工作区目录结构 |

首次启动时，脚本把镜像自带的用户环境复制到空的主目录。重建容器时会复用已有内容，`-s` 也会保留两个宿主机目录。更新镜像后，已有主目录不会被新镜像覆盖。需要全新环境时可指定另一个 `-w`。

默认 `workspace/` 已从 Git 和构建上下文中排除。请保护其中的 SSH 私钥。升级旧容器前，请先备份其未挂载的主目录文件。继续使用之前的 `-w` 路径即可沿用原项目代码。

### 项目独立存储

默认 `--storage project`。镜像、构建缓存、容器可写层和卷保存在 `setup.sh` 同级的 `.runtime/` 下。目录按运行时、机器标识和 UID 区分。临时下载也在该目录。套接字、锁和运行状态保存在本机短路径。Git 和镜像构建上下文都排除了 `.runtime/`。这里包含持久数据，请勿当作临时目录直接删除。

```bash
./setup.sh -p docker -c                    # 只查看配置，不启动服务
./setup.sh -p docker --engine info         # 启动或复用本项目的 Docker
./setup.sh -p docker --engine system df    # 查看本项目用量
./setup.sh -p podman --engine system df    # 查看本项目 Podman 用量
./setup.sh -p docker --daemon-stop         # 仅停止空闲的项目 Docker，保留数据
```

- `--storage-dir DIR` 可更改存储根目录。请指定一个专用目录，权限为 700。后续命令使用同一路径。`-w` 只管理主目录和代码。
- Docker 使用独立的 Unix 套接字、配置和数据目录。不会自动迁移共享实例里的镜像，也不会回退到共享实例。显式指定 `--storage system` 才会使用现有客户端配置。直接调用 `docker` 或 `podman` 可能访问共享资源，请用 `--engine` 管理项目实例。Docker 官方将[多实例运行](https://docs.docker.com/reference/cli/dockerd/#run-multiple-daemons)标为实验性功能。
- 为避免更改宿主机网桥和防火墙，项目 Docker 使用宿主机网络。SSH 默认仅监听 `127.0.0.1:2222`，`-P 0` 通过 Python 3 选择空闲端口。容器可访问宿主机本地服务，其他进程监听的端口也直接使用宿主机网络。仅运行可信镜像，注意端口冲突和对外监听地址。
- 在 NFS 上，以 root 运行 Podman 需要 `fuse-overlayfs` 和 `/dev/fuse`。不同存储服务器的能力有差异。[Rootless Podman](https://docs.podman.io/en/latest/markdown/podman.1.html#rootless-mode) 请用 `--storage-dir` 指向本地磁盘。
- Ubuntu 的两种模式都在首次安装证书时安装 `apt-utils`。首次配置该包前可能仍有一条 debconf 延迟配置提示。
- Ubuntu 镜像保留构建时的软件包索引，新容器可直接执行 `sudo apt install <软件包名>`。使用旧镜像或下载时遇到 404，请先执行 `sudo apt update`。

### Docker 自动选择存储驱动

运行 `./setup.sh -p docker --engine info --format '{{.Driver}} {{.DockerRootDir}}'` 可以启动或复用项目实例，查看实际驱动和存储路径，不会构建镜像。

- 默认使用 `--storage-driver auto`。新目录按 `overlay2` → `fuse-overlayfs` → `vfs` 的顺序尝试。已识别的网络文件系统从 `fuse-overlayfs` 开始。Docker 明确报驱动不支持时才尝试下一个驱动，缺少 FUSE 支持时跳过该项。
- 所有尝试都使用同一个目录，默认为项目的 `.runtime/`，也可以用 `--storage-dir DIR` 指定。脚本不会自动换盘或连接系统 Docker。VFS 会复制各层，完整镜像的构建可能更慢，磁盘占用也会更大。
- 已有数据沿用原驱动。如需换驱动，请使用新目录并指定 `--storage-driver overlay2`、`--storage-driver fuse-overlayfs` 或 `--storage-driver vfs`。指定驱动后不再自动切换。遇到磁盘已满等无关错误时，脚本会停止并提示原因。

### V2.1.2 的 SSH 登录和断网使用

- 如果密码已接受却立即断开，先查看容器日志中的 `pam_open_session`。默认 `--ssh-loginuid auto` 只在容器继承了不同的审计 UID 时，单独验证系统默认的 `pam_loginuid` 规则。仅当该规则返回会话错误 14 时才启用兼容处理。审计 UID 可能沿用启动者的值（包括 0），登录认证和实际 Shell 用户保持不变。
- 需要逐用户审计的机器请在创建时指定 `--ssh-loginuid strict`，此时必需规则失败会拒绝登录。缺少探测接口时也会保留原规则。手工修改和自定义规则会保留，分享快照前请核对。
- Full 构建先安装本地 Zsh 配置，只加载可用的插件，登录时不会联网安装。网络恢复后，在新版 Full 主目录中按需运行 `install_omz`、`install_zsh_plugins` 或 `install-conda`，再重新打开 Zsh。已有主目录会沿用原来的启动文件。
- Ubuntu 外部 LLVM 下载失败后尝试发行版 Clang，仍不可用时保留 GCC。Miniconda 未通过校验时不会执行，系统 Python 仍可使用。
- 断网时继续指定原来的 `--storage-dir` 和工作区。用 `--start` 启动已停止的受管环境，用 `-r` 从本地镜像创建容器，或用 `--load FILE` 加载可信归档。旧容器没有归属标签，请核实名称后用 `--engine start 容器名`。首次构建仍需要基础镜像和必要系统包。

### V2.1.1 多环境管理

命名环境默认自动分配 SSH 端口。名称使用小写字母、数字、下划线和连字符，首字符为字母或数字，最长 63 个字符，保留名称 `homes`。环境名决定容器名和两个挂载目录的名称。未命名时沿用原来按系统和模式生成的名称。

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

工作区根目录的 `environments.log`（权限 `0600`）列出各环境的状态、镜像、挂载路径、SSH 端口，以及在宿主机上登录和重设 SSH/sudo 密码的命令。文件不保存密码或私钥。创建、启动、重启、暂停、删除环境或用 `--ip` 查询时自动刷新。直接操作容器后，可运行 `./setup.sh -p docker --list-envs` 刷新。请沿用创建时的运行时、存储和 `-w` 选项。

- `--halt` 保留容器，`-s` 删除容器。管理时沿用原来的运行时、工作区和存储路径。替换同名环境需要确认，非交互模式须显式传入 `--replace`。脚本先核对项目路径、宿主机 UID、工作区及环境名。无标签旧容器请先备份并使用新名称。原始 `--engine` 命令不做归属检查。
- 新容器通过 SSH 和目录可写性检查后才移除旧容器。失败时恢复旧容器及其启停状态，挂载文件和镜像标签不在回滚范围内。
- `--gpu auto` 为默认值，`--gpu none` 关闭。`auto` 在检测到支持时请求全部显卡，`all` 和编号列表要求运行时支持 NVIDIA。项目 Docker 启动时注册已安装的 NVIDIA runtime。Podman 使用 `nvidia-ctk cdi list` 中的设备。安装驱动后，需重启空闲的项目 Docker。
- `--clean-cache` 只清理本项目独占存储中超过 24 小时的 Docker 未使用构建缓存或带项目标签的 Podman 悬空镜像。先用 `--dry-run` 查看范围和命令，显示的总用量不等于可释放量。不清理系统存储、卷、主目录和代码。旧版未标记的存储只支持查看。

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
./setup.sh -p podman

# 需要时显式使用 Docker
./setup.sh -p docker -a 127.0.0.1 -P 2222

# 或者指定操作系统版本和构建模式
./setup.sh -o ubuntu2404 -m full       # Ubuntu 24.04，完整模式
./setup.sh -o ubuntu2004 -m minimal    # Ubuntu 20.04，精简模式
./setup.sh -o centos8 -m full          # CentOS Stream 8，完整模式
./setup.sh -p podman -o ubuntu2204 -b
```

### 构建模式

- **slim** 适合快速编译和测试，包含 SSH、Git、GCC/G++、CMake、Make 和系统 Python。
- **minimal** 保留扩展开发库、Python 开发工具和发行版相关工具，默认 Bash。
- **full** 为默认模式，使用 Zsh。会尝试安装 LLVM、Miniconda、Oh My Zsh 和插件。实际结果取决于下载和主目录状态。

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
| `-m MODE` | 构建模式：`slim`、`minimal` 或 `full`（默认：full） |
| `-b` | 构建镜像、启动容器并显示 IP    |
| `-r` | 从本地镜像新建容器，恢复已停止的容器用 `--start`|
| `-i` | 仅显示容器 IP                  |
| `-s` | 停止并删除容器                 |
| `-c` | 显示当前配置信息               |
| `-w, --workspace-dir DIR` | 主目录与项目代码的根目录，默认位于项目的 `workspace/` |
| `-a, --ssh-bind-address IP` | SSH 绑定地址，默认 `127.0.0.1` |
| `-P, --ssh-host-port PORT` | 宿主机 SSH 端口，默认 `2222`，`0` 自动分配 |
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

### 网络、地区和登录

`setup.sh` 只通过命令行接收工作区、运行时、SSH 地址和端口。使用 `-c` 预览配置。旧版的四个环境变量不再生效。

- 默认 `--region auto` 先检查本地缓存。以 Ubuntu 为例，缓存未命中时依次拉取 Docker Hub、[Google 缓存](https://docs.cloud.google.com/artifact-registry/docs/pull-cached-dockerhub-images)、[DaoCloud](https://docs.daocloud.io/tf/community/mirror/)。有 `timeout` 时每个候选源最多等待 90 秒。镜像可能不齐全。只信任指定仓库时用 `--base-image`，并确保与 `-o` 匹配。
- `--region cn` 优先使用国内源，`--region global` 不使用国内镜像。Dockerfile 为系统仓库、LLVM 和 Miniconda 配置了官方与清华源。部分资源仍需要访问上游，例如 LLVM 签名密钥和 GitHub。
- `HTTP_PROXY` 和 `HTTPS_PROXY` 传给构建步骤和新启动的项目 Docker 服务。若 `FROM` 超时，检查 [Docker 守护进程代理](https://docs.docker.com/engine/daemon/proxy/)。脚本不会改写宿主机配置。
- 默认使用美国俄勒冈州（OR）的太平洋时间（`America/Los_Angeles`），自动切换夏令时。默认语言环境为 `en_US.UTF-8`，支持中文文件名和内容。可在容器中用 `LANG=zh_CN.UTF-8 date` 查看中文日期。
- 镜像不带默认密码。启动时加 `--ssh-key "$HOME/.ssh/id_ed25519.pub"`，或运行 `./setup.sh -p docker --engine exec -it dev_ubuntu2404_full_sheen passwd sheen` 为该容器设置 SSH 和 sudo 密码。按实际版本替换容器名。使用 `ssh -p 2222 sheen@127.0.0.1` 登录。
- 完全关闭自动挂载与特权可传入 `--ascend none --gpu none --cann none --no-privileged --ssh-key none`。

### 在两台机器间迁移

在源机器先构建。将示例仓库替换为自己的私有仓库，并在两台机器上按需登录。可选的快照和离线方式见[迁移示例](docs/EXAMPLES.md#migration)。

```bash
./setup.sh -p docker -o ubuntu2404 -m full -w /data/us
docker login registry.example.com
./setup.sh -p docker -o ubuntu2404 --push registry.example.com/team/dev:24.04-v1
```

新机器拉取本项目并执行以下命令。脚本读取镜像上的系统和模式标签，无需重新构建。

```bash
docker login registry.example.com
./setup.sh -p docker --pull registry.example.com/team/dev:24.04-v1 -w /data/sg --ssh-key "$HOME/.ssh/id_ed25519.pub"
```

此时项目代码位于 `/data/sg/dev_ubuntu2404_full_sheen`，主目录位于 `/data/sg/homes/dev_ubuntu2404_full_sheen`。默认发布构建镜像。`--snapshot` 可保留在 `/opt` 等非挂载路径下安装的软件。两个挂载目录中的修改都要单独同步，包括后来安装到主目录的 Conda 环境。发布前请检查凭据，只恢复可信、架构兼容的镜像。

---

## 🏗️ 容器细节

- **默认容器用户：** `sheen`
- **容器命名：** 容器名称基于操作系统版本和构建模式
  - 格式：`dev_<os_version>_<mode>_<username>`
  - 示例：`dev_ubuntu2204_full_sheen`
- **SSH 支持：** 项目 Docker 直接监听指定端口，其他模式转发至容器 22 端口
- **GPU 支持：** 自动检测，可用 `--gpu none` 关闭
- **Shell：** ZSH（完整模式）或 Bash（精简模式）

---

## 🛠️ 常用命令

### 容器管理

先安装上面的 [`dc` 命令](#用-dc-管理项目-docker)。以下示例使用未命名的 Ubuntu 24.04 Full 环境。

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

使用 Podman 时，用 dc -p podman，并在管理命令中将 `-p docker` 改为 `-p podman`。

### 文件传输

```shell
# 从主机复制文件到容器
dc cp /path/to/local/file $container_name:/home/$container_user_name/

# 从容器复制文件到主机
dc cp $container_name:/home/$container_user_name/file /path/to/local/
```

---

## 🌐 代理配置

项目提供了代理管理脚本：

```shell
cd scripts
./set_proxy.sh -s [PROXY_URL]   # 设置代理（省略 URL 时自动检测）
./set_proxy.sh -u               # 取消代理
./set_proxy.sh -t               # 测试代理连通性
./set_proxy.sh -st              # 显示当前代理状态
./set_proxy.sh -h               # 显示帮助
```

- 只设置 Shell 环境变量，不改写工具配置。新开登录会话后生效。使用 `--restore` 撤销本版脚本设置。已有主目录需要自行更新代理脚本，旧版改写的配置需从备份恢复。

---

## 🧩 ZSH 和开发工具

### 构建模式对比

| 功能 | full | minimal | slim |
|---|---|---|---|
| Shell | Zsh | Bash | Bash |
| GCC、CMake 和系统 Python | 有 | 有 | 有 |
| Boost 等开发库 | 有 | 有 | 按需自行安装 |
| LLVM、Miniconda 和 Zsh 插件 | 尝试安装 | 无 | 无 |

### 完整模式功能

以下为完整模式的目标配置。请用 `--components` 核对实际工具。

#### ZSH 配置
- **Oh My Zsh:** 预装了常用插件（如安装成功）
- **备选配置:** 即使 Oh My Zsh 安装失败，基本 ZSH 设置也能工作
- **助手函数:** 提供手动安装命令

#### 开发工具
- **LLVM/Clang:** 完整工具链（Ubuntu 24.04 使用版本 20，其他 Ubuntu 使用版本 18），包括 clangd、lld、lldb
- **Python:** Miniconda 发行版，带 conda 包管理器
- **构建工具:** gcc、cmake、ninja、make、autotools
- **额外工具:** ripgrep、tmux、jq 等

### 助手命令（仅完整模式）

如果 Oh My Zsh 未安装，网络恢复后可以在 Zsh 中执行以下命令。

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
   - 独立 Docker 需要 root 权限。非 root 用户可选本机 Podman。使用 `--storage system` 时需有对应服务的访问权限。

2. **网络连接问题**
   - 容器无法联网时，请尝试设置 HTTP/HTTPS 代理
   - 使用代理脚本或直接设置环境变量
   - 如果网络连接有问题，Oh My Zsh 和插件可能无法安装，但容器仍可正常工作

3. **容器启动失败**
   - 查看容器日志：`./setup.sh -p docker --engine logs $container_name`
   - 如尝试使用 GPU，请检查 GPU 支持：`./setup.sh -p docker --engine info | grep -i runtime`

4. **已创建环境无法通过公钥登录**

   在宿主机沿用原来的运行时、存储、工作区和名称。以下示例给运行中的 `npu-dev` 添加一把公钥，无需重建、重启或设置密码。

   ```bash
   ./setup.sh -p docker --name npu-dev --add-ssh-key auto
   ./setup.sh -p docker --name npu-dev -i
   ```

   `auto` 只在宿主机 `~/.ssh/*.pub` 中恰有一个有效候选时选用。多把公钥或文件没有 .pub 后缀时，直接指定任意文件名，例如 `--add-ssh-key "/data/keys/my public key"`。文件须仅含一条标准 OpenSSH 公钥。使用输出的端口和配对私钥登录，例如 `ssh -o IdentitiesOnly=yes -i ~/.ssh/id_rsa -p 50641 sheen@127.0.0.1`。私钥留在登录客户端。

   `--add-ssh-key` 保留已有授权并去重，写入持久化主目录的 `.ssh/authorized_keys`。同一主目录重建后授权仍然有效。新建时可用 `--ssh-key auto` 或指定公钥路径，挂载的源文件需保留。省略选项时自动挂载唯一有效公钥。多把时交互选择，非交互时请指定路径。未找到时继续创建。用 `--ssh-key none` 禁用挂载，已有授权不受影响。

5. **ZSH 配置问题**
   - 如 Oh My Zsh 未正确安装，使用 `install_omz` 助手函数
   - 如插件不工作，使用 `install_zsh_plugins` 函数
   - 安装插件后记得重启 shell

---

## 🎨 个性化定制

- 你可以根据开发需求自定义 `Dockerfile`，添加额外软件包或配置。
- Docker 和 Podman 共用 `Dockerfile` 和 `scripts/container/`。构建时由 `configure-sources.sh` 配置软件源，再按发行版选择 `ubuntu-packages.sh` 或 `centos-packages.sh` 安装工具并清理软件包缓存。Full 模式额外安装 Zsh 和 LLVM。容器启动时由 `entrypoint.sh` 处理用户映射并启动 SSH。
- `setup.sh` 在宿主机上加载 `scripts/runtime.sh`，负责启动独立 Docker 服务或为本地 Podman 指定存储目录。用户代理工具保留在 `scripts/set_proxy.sh`。

---

## 📚 参考链接
- [Docker 官方文档](https://docs.docker.com/)
- [NVIDIA Container Toolkit](https://github.com/NVIDIA/nvidia-docker)
- [Oh My Zsh](https://ohmyz.sh/)
- [参考仓库](https://github.com/zhiqiangzz/docker-dev.git)

---

## 📝 更新日志

- **2026-12-17** ([V2.3.1](docs/releases/V2.3.1.md)) 新增工作区环境日志，修复 Ubuntu 软件包索引和项目 Docker 主机名解析问题
- **2026-12-16** ([V2.3.0](docs/releases/V2.3.0.md)) 自动检测设备、默认开启容器特权、昇腾计算验证和 SSH 公钥补装
- **2026-12-16** ([V2.2.0](docs/releases/V2.2.0.md)) 昇腾设备挂载、轻量构建与离线诊断
- **2026-12-16** ([V2.1.2](docs/releases/V2.1.2.md)) SSH 会话修复、离线终端配置与交互登录测试
- **2026-12-15** ([V2.1.1](docs/releases/V2.1.1.md)) 容器归属检查、替换回滚、多环境、缓存管理、GPU 选择及 CentOS 兼容修复
- **2026-12-15** ([V2.1.0](docs/releases/V2.1.0.md)) 持久化主目录、项目独立存储和镜像迁移
  - 通过命令行选择 Docker 或 Podman，配置工作区和 SSH。
  - Ubuntu 和 CentOS 使用各自的安装脚本，支持区域软件源。
  - 替换旧容器前请阅读[升级说明](docs/releases/V2.1.0.md)。
- **2026-01-29**：(V2.0.0) 增加多操作系统支持和构建模式
  - 支持 Ubuntu 20.04、22.04、24.04
  - 支持 CentOS 7、Stream 8
  - 三种构建模式，slim 为基础工具集。其余两种如下。精简模式和完整模式
  - 通过命令行参数灵活配置
- **2025-05-30**：(V0.1.1) 修复工作区挂载问题并增强 ZSH 配置的可靠性
- **2025-05-29**：(V0.1.0) 首次发布
