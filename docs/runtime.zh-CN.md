# 存储与设备

[项目首页](../README.zh-CN.md) · [文档目录](README.md) · [English](runtime.md)

## 为当前机器固定 Docker 存储

多台机器共用一个仓库时，可以把镜像和构建缓存放在各自的本地磁盘。先确认磁盘已经挂载。以下示例以 root 执行，使用专用目录，请勿指向系统 Docker 的数据目录。

```bash
findmnt -T /data
./setup.sh --init-storage --storage-dir /data/my-dev/.runtime --storage-driver overlay2
./scripts/dc storage
./scripts/dc info --format '{{.Driver}} {{.DockerRootDir}}'
```

也可用 `./scripts/dc storage-init /data/my-dev/.runtime --storage-driver overlay2`。初始化创建私有目录并保存配置，不启动 Docker。第三条命令预览配置，第四条会启动或复用项目 Docker，请核对实际驱动和路径。指定 `overlay2` 时启动失败不会回退到 VFS。

- 配置按机器标识、用户 UID 和仓库绝对路径分开保存，位于 `${XDG_CONFIG_HOME:-$HOME/.config}/dev-container/`。之后 `./setup.sh` 和 `dc` 默认使用该项目 Docker，代码和主目录仍由 `-w` 控制。
- `-p podman` 或 `--storage system` 跳过配置。单次传入 `--storage-dir` 会跳过保存的目录和驱动。只传 `--storage-driver` 则仅覆盖驱动。已有 VFS 数据请保留在原目录，换新目录使用 overlay2。
- `dc storage-clean --dry-run` 预览缓存清理。若要取消固定，先按需停止旧环境和空闲守护进程，再运行 `dc storage-reset` 或 `./setup.sh --reset-storage`。重置只移除配置，不会停止服务、迁移或删除数据。

## Docker 与 Podman 对比

| 运行时 | 默认行为 | 典型用途 |
|--------|----------|----------|
| Podman | 默认优先 | 无根容器开发、Linux 现代工作流 |
| Docker | 兼容支持 | 传统 Docker 开发环境 |

## 项目独立存储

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

## Docker 自动选择存储驱动

运行 `./setup.sh -p docker --engine info --format '{{.Driver}} {{.DockerRootDir}}'` 可以启动或复用项目实例，查看实际驱动和存储路径，不会构建镜像。

- 默认使用 `--storage-driver auto`。新目录按 `overlay2` → `fuse-overlayfs` → `vfs` 的顺序尝试。已识别的网络文件系统从 `fuse-overlayfs` 开始。Docker 明确报驱动不支持时才尝试下一个驱动，缺少 FUSE 支持时跳过该项。
- 所有尝试都使用同一个目录，默认为项目的 `.runtime/`，也可以用 `--storage-dir DIR` 指定。脚本不会自动换盘或连接系统 Docker。VFS 会复制各层，完整镜像的构建可能更慢，磁盘占用也会更大。
- 已有数据沿用原驱动。如需换驱动，请使用新目录并指定 `--storage-driver overlay2`、`--storage-driver fuse-overlayfs` 或 `--storage-driver vfs`。指定驱动后不再自动切换。遇到磁盘已满等无关错误时，脚本会停止并提示原因。

## 设备、诊断与构建模式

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
- `dc check-cann npu` 在容器中以 sheen 编译和链接 [ACLNN 示例](../tests/ascend-add.cpp)。`dc check-ascend npu` 还会在容器逻辑卡 0 上执行向量加法并校验结果 6、8、10、12。只有后者成功才证明可以计算。若遇到驱动错误 87 或 -8020，请核对[华为设备占用排查说明](https://www.hiascend.com/document/caselibrary/detail/topic_0000002238354198)，联系管理员确认设备分配。
- `--check-ascend` 和兼容别名 `--check-ascend-root` 以容器 root 执行，只用于可信环境。`--check-ascend-user` 以开发用户 `sheen` 执行相同计算，不自动提权。组件报告和 `--check-cann` 也使用 `sheen`。加入 sudo 组允许通过 sudo 执行管理员命令，普通登录会话仍使用个人 UID。
- `--doctor` 离线检查，添加 `--check-network` 才会访问外部站点。命名环境的 `--save` 和 `--push` 会核对原镜像。标签已变时请用 `--image REF` 显式指定。
- `slim` 保留 SSH、Git、GCC/G++、CMake、Make 和系统 Python。minimal 仍包含扩展开发库。Full 默认尽力安装可选工具。用 `--strict-tools` 要求构建时组件检查通过。新版运行中容器用 `--components` 查看实际结果，`--repair-tools` 联网重试缺失的 Full 主目录工具。系统工具缺失时重建镜像。已有主目录会覆盖镜像内的用户配置。
