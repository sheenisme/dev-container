# Managing environments

[Home](../README.md) · [Documentation](README.md) · [中文](environments.zh-CN.md)

## Use `dc` for project Docker

Optionally install `dc` from the repository root. Add `~/.local/bin` to PATH and remove any old dc shell function. The symlink follows this checkout. You can also run `./scripts/dc` directly.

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

Run `source <(dc completion bash)` or `source <(dc completion zsh)` for completion. Default is project Docker. Reuse your original storage and workspace options. Managed commands check ownership and stop preserves the container. Raw commands including logs and `dc engine CMD` bypass ownership checks.

## Managing multiple environments

Named environments get a free SSH port by default. Use up to 63 lowercase letters, digits, underscores or hyphens, starting with a letter or digit. The name `homes` is reserved. Names select separate containers and mount directories. Omitting the name keeps the OS and mode defaults.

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

The workspace root contains `environments.log` (mode `0600`). It lists status, image, paths, SSH ports and host commands to log in or reset the SSH/sudo password. No passwords or private keys are stored. Creating, starting, restarting, halting, removing or querying an environment with `--ip` refreshes this snapshot. Run `./setup.sh -p docker --list-envs` to refresh after external changes. Use the same runtime, storage and `-w` options.

- `--halt` keeps the container. `-s` removes it. Use the same runtime, workspace and storage path for subsequent commands. Replacement requires confirmation or explicit `--replace`. The project path, host UID, workspace and environment must match. Back up legacy containers and use a different name. Raw `--engine` commands bypass these checks.
- Failed SSH or mount checks restore the previous container and running state. Bind mount edits and image tags are outside rollback.
- `--gpu auto` is the default. Disable with `--gpu none`. `auto` requests all GPUs when detected. Explicit `all` or numeric lists require NVIDIA support. Project Docker registers an installed NVIDIA runtime at startup. Restart the idle project daemon after installation. Podman checks `nvidia-ctk cdi list`.
- `--clean-cache` removes unused Docker build cache or dangling project-labelled Podman images older than 24 hours only in a dedicated, marked project store. Preview scope and commands with `--dry-run`. Totals are not estimates of reclaimed space. System storage, volumes, home and code mounts are excluded. Older unmarked stores support reporting only.

## Runtime behavior

- Default runtime priority: `podman` → `docker`
- Both runtimes default to `workspace/` next to `setup.sh`, regardless of the calling directory. Override the root with `-w DIR` and preview the paths with `-c`.

For example, `./setup.sh -p docker -o ubuntu2404 -m full` uses these paths.

| Host path relative to the project | Container path | Contents |
|---|---|---|
| `workspace/homes/dev_ubuntu2404_full_sheen/` | `/home/sheen` | Dotfiles, `.ssh`, `.vscode-server`, Miniconda and caches |
| `workspace/dev_ubuntu2404_full_sheen/` | `/home/sheen/workspace` | Project code, retaining the previous layout |

On first use the script copies the image's initial home into an empty host directory. Existing files survive container replacement and `-s`. Rebuilding the image leaves a populated home unchanged. Choose another `-w` for a fresh environment.

Git and the build context exclude the default `workspace/`. Protect private SSH keys stored there. Before replacing an older container, back up its unmounted home files. Use the previous `-w` root to keep using existing project code.

## Container Details

- **Default container user:** `sheen`
- **Container naming:** Containers are named based on OS version and build mode
  - Format: `dev_<os_version>_<mode>_<username>`
  - Example: `dev_ubuntu2204_full_sheen`
- **SSH enabled:** Project Docker binds the specified port directly. Other modes forward to port 22.
- **GPU support:** Auto-detected, disable with `--gpu none`
- **Shell:** ZSH (full mode) or Bash (minimal mode)

## Container Management

Install the [`dc` command](#use-dc-for-project-docker) above first. These examples use an unnamed Ubuntu 24.04 Full environment.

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

For Podman, replace `-p docker` with `-p podman` in the management commands and use dc -p podman.

## File Transfer

```shell
# Copy files from host to container
dc cp /path/to/local/file $container_name:/home/$container_user_name/

# Copy files from container to host
dc cp $container_name:/home/$container_user_name/file /path/to/local/
```

## Move between machines

Build once on the source machine. Replace the registry with your private repository and authenticate on both machines as needed. See [migration examples](EXAMPLES.md#migration) for snapshots and offline transfers.

```bash
./setup.sh -p docker -o ubuntu2404 -m full -w /data/us
docker login registry.example.com
./setup.sh -p docker -o ubuntu2404 --push registry.example.com/team/dev:24.04-v1
```

On the new machine, clone this project and run the following. Image labels provide the OS and build mode automatically.

```bash
docker login registry.example.com
./setup.sh -p docker --pull registry.example.com/team/dev:24.04-v1 -w /data/sg --ssh-key "$HOME/.ssh/id_ed25519.pub"
```

Project code lives under `/data/sg/dev_ubuntu2404_full_sheen`, and the home under `/data/sg/homes/dev_ubuntu2404_full_sheen`. Publishing uses the built image by default. Use `--snapshot` for later changes outside mounts, such as tools in `/opt`. Sync both mounted directories separately, including any Conda environments you added in the home. Check for credentials before sharing and restore only trusted images for a compatible CPU.
