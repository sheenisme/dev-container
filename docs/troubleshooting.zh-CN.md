# SSH、网络与排错

[项目首页](../README.zh-CN.md) · [文档目录](README.md) · [English](troubleshooting.md)

## 网络、地区和登录

`setup.sh` 只通过命令行接收工作区、运行时、SSH 地址和端口。使用 `-c` 预览配置。旧版的四个环境变量不再生效。

- 默认 `--region auto` 先检查本地缓存。以 Ubuntu 为例，缓存未命中时依次拉取 Docker Hub、[Google 缓存](https://docs.cloud.google.com/artifact-registry/docs/pull-cached-dockerhub-images)、[DaoCloud](https://docs.daocloud.io/tf/community/mirror/)。有 `timeout` 时每个候选源最多等待 90 秒。镜像可能不齐全。只信任指定仓库时用 `--base-image`，并确保与 `-o` 匹配。
- `--region cn` 优先使用国内源，`--region global` 不使用国内镜像。Dockerfile 为系统仓库、LLVM 和 Miniconda 配置了官方与清华源。部分资源仍需要访问上游，例如 LLVM 签名密钥和 GitHub。
- `HTTP_PROXY` 和 `HTTPS_PROXY` 传给构建步骤和新启动的项目 Docker 服务。若 `FROM` 超时，检查 [Docker 守护进程代理](https://docs.docker.com/engine/daemon/proxy/)。脚本不会改写宿主机配置。
- 默认使用美国俄勒冈州（OR）的太平洋时间（`America/Los_Angeles`），自动切换夏令时。默认语言环境为 `en_US.UTF-8`，支持中文文件名和内容。可在容器中用 `LANG=zh_CN.UTF-8 date` 查看中文日期。
- 镜像不带默认密码。启动时加 `--ssh-key "$HOME/.ssh/id_ed25519.pub"`，或运行 `./setup.sh -p docker --engine exec -it dev_ubuntu2404_full_sheen passwd sheen` 为该容器设置 SSH 和 sudo 密码。按实际版本替换容器名。使用 `ssh -p 2222 sheen@127.0.0.1` 登录。
- 完全关闭自动挂载与特权可传入 `--ascend none --gpu none --cann none --no-privileged --ssh-key none`。

## SSH 登录和断网使用

- 如果密码已接受却立即断开，先查看容器日志中的 `pam_open_session`。默认 `--ssh-loginuid auto` 只在容器继承了不同的审计 UID 时，单独验证系统默认的 `pam_loginuid` 规则。仅当该规则返回会话错误 14 时才启用兼容处理。审计 UID 可能沿用启动者的值（包括 0），登录认证和实际 Shell 用户保持不变。
- 需要逐用户审计的机器请在创建时指定 `--ssh-loginuid strict`，此时必需规则失败会拒绝登录。缺少探测接口时也会保留原规则。手工修改和自定义规则会保留，分享快照前请核对。
- Full 构建先安装本地 Zsh 配置，只加载可用的插件，登录时不会联网安装。网络恢复后，在新版 Full 主目录中按需运行 `install_omz`、`install_zsh_plugins` 或 `install-conda`，再重新打开 Zsh。已有主目录会沿用原来的启动文件。
- Ubuntu 外部 LLVM 下载失败后尝试发行版 Clang，仍不可用时保留 GCC。Miniconda 未通过校验时不会执行，系统 Python 仍可使用。
- 断网时继续指定原来的 `--storage-dir` 和工作区。用 `--start` 启动已停止的受管环境，用 `-r` 从本地镜像创建容器，或用 `--load FILE` 加载可信归档。旧容器没有归属标签，请核实名称后用 `--engine start 容器名`。首次构建仍需要基础镜像和必要系统包。

## 代理配置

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

## 常见问题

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
