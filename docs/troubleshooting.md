# SSH, networking and troubleshooting

[Home](../README.md) · [Documentation](README.md) · [中文](troubleshooting.zh-CN.md)

## Networking, locale and login

The runtime, workspace, SSH bind address and port are CLI options only. Their previous environment variables are ignored. Preview settings with `-c`.

- `--region auto` checks the local cache first. For Ubuntu, pulls try Docker Hub, [Google's cache](https://docs.cloud.google.com/artifact-registry/docs/pull-cached-dockerhub-images) and [DaoCloud](https://docs.daocloud.io/tf/community/mirror/) in sequence. Each candidate gets 90 seconds when `timeout` is available. Mirrors may lack some tags. Use `--base-image` to restrict the build to a trusted base matching `-o`.
- `--region cn` prefers Chinese mirrors. `--region global` skips them. The Dockerfile supports upstream and Tsinghua sources for system packages, LLVM and Miniconda. Some dependencies still require upstream access, including the LLVM signing key and GitHub.
- `HTTP_PROXY` and `HTTPS_PROXY` apply to build steps and newly started project Docker daemons. For a timeout at `FROM`, check the [Docker daemon proxy](https://docs.docker.com/engine/daemon/proxy/). The script leaves host settings untouched.
- The default is Pacific time in Oregon (OR), USA (`America/Los_Angeles`), with automatic daylight saving adjustments. The `en_US.UTF-8` locale supports Chinese text and filenames. Try `LANG=zh_CN.UTF-8 date` for Chinese output.
- Images ship without a shared password. Start with `--ssh-key "$HOME/.ssh/id_ed25519.pub"` or set an SSH and sudo password with `./setup.sh -p docker --engine exec -it dev_ubuntu2404_full_sheen passwd sheen`. Adjust the name to your configuration. Connect with `ssh -p 2222 sheen@127.0.0.1`.
- To disable these automatic mounts and privileges, use `--ascend none --gpu none --cann none --no-privileged --ssh-key none`.

## SSH and unreliable networks

- If SSH accepts a password but closes the session, check the container logs for `pam_open_session`. With `--ssh-loginuid auto`, a container with a different inherited audit UID probes the stock `pam_loginuid` rule separately. Only error 14 on that rule enables the session exception. This can leave the audit UID set to the launcher's UID, including 0. Authentication and the actual shell user stay unchanged.
- Where per-user audit attribution is mandatory, create the container with `--ssh-loginuid strict`. A failed required rule then blocks login. If the PAM probe API is unavailable, the rule stays required. Custom rules and manual fixes are preserved. This includes manual changes in snapshots.
- Full builds install a local Zsh configuration first. The shell loads only available plugins and does not run a network installer on login. Retry with `install_omz`, `install_zsh_plugins` or `install-conda` from a new Full home when the connection recovers. Reopen Zsh afterwards. Existing homes keep their startup files.
- If external LLVM downloads fail, Ubuntu tries distribution Clang, then keeps GCC. An unverified Miniconda download is never executed. System Python remains available.
- For offline use, keep the original `--storage-dir` and workspace. Use `--start` for a stopped managed environment, `-r` to create from a local image, or `--load FILE` for a trusted archive. Use `--engine start NAME` only for a verified legacy container without ownership labels. A fresh build still requires a base image and essential OS packages.

## Proxy Configuration

A helper script is provided for proxy management:

```shell
cd scripts
./set_proxy.sh -s [PROXY_URL]   # Set proxy or detect a local proxy
./set_proxy.sh -u               # Unset proxy
./set_proxy.sh -t               # Test proxy connection
./set_proxy.sh -st              # Show current proxy status
./set_proxy.sh -h               # Show help
```

- The helper sets shell variables without rewriting tool configuration. Start a new login session after changes. Use `--restore` to remove its overrides. Existing homes retain old scripts. Restore any previous configuration loss from backup.

## Common Issues

1. **Docker permissions**
   - Project Docker requires root. Non-root users can choose local Podman. System mode requires access to the selected service.

2. **Network connectivity issues**
   - If the container can't access the internet, try setting HTTP/HTTPS proxies
   - Use the proxy helper script or set environment variables
   - Oh My Zsh and plugins may not install if there's no internet connection, but the container will still work

3. **Container startup failures**
   - Check container logs: `./setup.sh -p docker --engine logs $container_name`
   - Verify GPU support if attempting to use it: `./setup.sh -p docker --engine info | grep -i runtime`

4. **Repair SSH login after creation**

   Reuse the original runtime, storage, workspace and name. Add a public key to the running environment without a restart or rebuild.

   ```bash
   ./setup.sh -p docker --name npu-dev --add-ssh-key auto
   ./setup.sh -p docker --name npu-dev -i
   ```

   Auto selects exactly one valid `~/.ssh/*.pub` candidate. For multiple candidates or a file with any other name, use an explicit path such as `--add-ssh-key "/data/keys/my public key"`. Supply a single plain OpenSSH public key. Connect using the printed port and the matching private key on the client, e.g. `ssh -o IdentitiesOnly=yes -i ~/.ssh/id_rsa -p 50641 sheen@127.0.0.1`.

   This preserves existing entries and avoids duplicates in the persistent home’s `.ssh/authorized_keys`. Authorization survives recreation with that home. At creation, `--ssh-key auto` or a public key path uses a read-only mount instead. Keep its source file available. By default a single valid public key is mounted automatically. Choose interactively among multiple keys or supply a path in automation. Creation continues without a key when none is found. Use `--ssh-key none` to skip mounting without revoking existing entries.

5. **ZSH configuration issues**
   - If Oh My Zsh didn't install properly, use the `install_omz` helper function
   - If plugins aren't working, use the `install_zsh_plugins` function
   - Make sure to restart your shell after installing plugins
