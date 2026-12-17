# 环境管理

[项目首页](../README.zh-CN.md) · [文档目录](README.md) · [English](environments.md)

## 用 `dc` 管理项目 Docker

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

## 多环境管理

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

## 运行时行为

- 默认运行时优先级：`podman` → `docker`
- Docker 和 Podman 均默认使用 `setup.sh` 同级的 `workspace/`，与启动命令时所在的目录无关。用 `-w DIR` 更改根目录，`-c` 查看实际路径。

以 `./setup.sh -p docker -o ubuntu2404 -m full` 为例：

| 项目下的宿主机路径 | 容器内路径 | 内容 |
|---|---|---|
| `workspace/homes/dev_ubuntu2404_full_sheen/` | `/home/sheen` | 用户配置、`.ssh`、`.vscode-server`、Miniconda、缓存等 |
| `workspace/dev_ubuntu2404_full_sheen/` | `/home/sheen/workspace` | 项目代码，保留原有的工作区目录结构 |

首次启动时，脚本把镜像自带的用户环境复制到空的主目录。重建容器时会复用已有内容，`-s` 也会保留两个宿主机目录。更新镜像后，已有主目录不会被新镜像覆盖。需要全新环境时可指定另一个 `-w`。

默认 `workspace/` 已从 Git 和构建上下文中排除。请保护其中的 SSH 私钥。升级旧容器前，请先备份其未挂载的主目录文件。继续使用之前的 `-w` 路径即可沿用原项目代码。

## 容器细节

- **默认容器用户：** `sheen`
- **容器命名：** 容器名称基于操作系统版本和构建模式
  - 格式：`dev_<os_version>_<mode>_<username>`
  - 示例：`dev_ubuntu2204_full_sheen`
- **SSH 支持：** 项目 Docker 直接监听指定端口，其他模式转发至容器 22 端口
- **GPU 支持：** 自动检测，可用 `--gpu none` 关闭
- **Shell：** ZSH（完整模式）或 Bash（精简模式）

## 容器管理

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

## 文件传输

```shell
# 从主机复制文件到容器
dc cp /path/to/local/file $container_name:/home/$container_user_name/

# 从容器复制文件到主机
dc cp $container_name:/home/$container_user_name/file /path/to/local/
```

## 在两台机器间迁移

在源机器先构建。将示例仓库替换为自己的私有仓库，并在两台机器上按需登录。可选的快照和离线方式见[迁移示例](EXAMPLES.md#migration)。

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
