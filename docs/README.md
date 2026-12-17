# Documentation / 文档目录

[Project overview](../README.md) · [项目首页](../README.zh-CN.md) · [Quick start / 快速入门](QUICKSTART.md) · [Examples / 示例](EXAMPLES.md)

Run commands from the repository root. 请在仓库根目录执行文档中的命令。

| English | 中文 | Topics / 内容 |
| --- | --- | --- |
| [Managing environments](environments.md) | [环境管理](environments.zh-CN.md) | `dc`, SSH, workspaces, migration / 多环境、登录、目录与迁移 |
| [Storage and devices](runtime.md) | [存储与设备](runtime.zh-CN.md) | Docker, Podman, GPU, Ascend, CANN |
| [Configuration and tools](reference.md) | [参数与开发工具](reference.zh-CN.md) | CLI, OS, build modes, Zsh / 命令参数、系统和构建模式 |
| [Troubleshooting](troubleshooting.md) | [故障排查](troubleshooting.zh-CN.md) | SSH, proxies, offline use / 登录、代理与离线使用 |
| [Changelog](changelog.md) | [更新日志](changelog.zh-CN.md) | [Release notes / 版本说明](releases/) |

## CI

[Build workflow / 构建流程](../.github/workflows/build.yml) · [Container checks / 容器测试](../tests/container-check.bash)

The matrix uses the runner's Docker service or rootless Podman with project storage. Both test SSH login, workspace persistence, file ownership and development tools. Ubuntu 24.04 Minimal also tests image transfer from Podman to project Docker on push.

矩阵使用运行器的 Docker 服务或独立存储的无根 Podman。两种运行时都验证 SSH 登录、工作区持久化、文件归属和开发工具。推送时，Ubuntu 24.04 Minimal 还会测试从 Podman 到项目 Docker 的镜像迁移。

| OS | Slim | Minimal | Full |
| --- | --- | --- | --- |
| Ubuntu 20.04 | — | Podman | Podman |
| Ubuntu 22.04 | — | Docker | Podman |
| Ubuntu 24.04 | Podman + Docker smoke test | Podman | Docker |
| CentOS 7 | — | Podman | Podman |
| CentOS Stream 8 | Docker | Podman | Podman |
