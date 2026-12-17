# Storage and devices

[Home](../README.md) · [Documentation](README.md) · [中文](runtime.zh-CN.md)

## Pin Docker storage per host

With a shared checkout, keep images and build caches on each host's local disk. Verify the mount first. Run this example as root with a dedicated directory separate from the system Docker data root.

```bash
findmnt -T /data
./setup.sh --init-storage --storage-dir /data/my-dev/.runtime --storage-driver overlay2
./scripts/dc storage
./scripts/dc info --format '{{.Driver}} {{.DockerRootDir}}'
```

Alternatively, run `./scripts/dc storage-init /data/my-dev/.runtime --storage-driver overlay2`. Initialization creates a private directory and saves settings without starting Docker. The third command previews settings. The fourth starts or reuses project Docker to verify the actual driver and path. An explicit overlay2 request will fail instead of falling back to VFS.

- Settings live in `${XDG_CONFIG_HOME:-$HOME/.config}/dev-container/`, keyed by host identity, UID and absolute checkout path. Both `./setup.sh` and `dc` now default to this project Docker. The `-w` option still controls code and home directories.
- Explicit `-p podman` or `--storage system` bypasses the profile. A one-off `--storage-dir` bypasses both saved values. Passing only `--storage-driver` overrides just the driver. Use a fresh directory for overlay2 if your old store uses VFS.
- Preview cache cleanup with `dc storage-clean --dry-run`. Before switching back, stop old environments and their idle daemon if needed. Run `dc storage-reset` or `./setup.sh --reset-storage` to forget the settings. Reset leaves daemons and runtime data untouched.

## Docker vs Podman

| Runtime | Default behavior | Typical use |
|--------|------------------|-------------|
| Podman | Preferred by default | Rootless container development, modern Linux workflows |
| Docker | Supported fallback | Traditional Docker-based development setups |

## Project runtime storage

The default `--storage project` stores images, build cache, writable layers, volumes and temporary downloads under `.runtime/` next to `setup.sh`. Each runtime, machine and UID gets a separate directory. Sockets, locks and live state use short local paths. Git and the build context exclude `.runtime/`. It holds persistent data, so avoid deleting it as temporary cache.

```bash
./setup.sh -p docker -c                    # Preview settings without starting a daemon
./setup.sh -p docker --engine info         # Start or reuse project Docker
./setup.sh -p docker --engine system df    # Inspect project Docker usage
./setup.sh -p podman --engine system df    # Inspect project Podman usage
./setup.sh -p docker --daemon-stop         # Stop idle project Docker and keep its data
```

- Choose a dedicated private directory (mode 700) with `--storage-dir DIR`. Use that path on subsequent commands. The `-w` option controls only home and code mounts.
- Docker uses its own Unix socket, configuration and data root. Existing system images stay in their original store. Only `--storage system` selects the existing client configuration. Use `--engine` for project commands since bare Docker or Podman commands may target shared resources. Docker lists [running multiple daemons](https://docs.docker.com/reference/cli/dockerd/#run-multiple-daemons) as experimental.
- Project Docker disables bridge and firewall management and uses host networking. SSH listens on `127.0.0.1:2222` by default. Use `-P 0` with Python 3 to pick a free port. Containers can reach host-local services and their own listeners use host ports directly. Use trusted images and check listening addresses and port conflicts.
- On NFS, rootful Podman requires `fuse-overlayfs` and `/dev/fuse`. Support varies by storage server. For [rootless Podman](https://docs.podman.io/en/latest/markdown/podman.1.html#rootless-mode), point `--storage-dir` at a local filesystem.
- Both Ubuntu modes install `apt-utils` with the initial certificates. A debconf deferral message can still appear before that package is configured.
- Ubuntu images keep the package indexes from the build so you can run `sudo apt install <package>` immediately. Run `sudo apt update` first for older images or if a download returns 404.

## Automatic Docker storage driver selection

Run `./setup.sh -p docker --engine info --format '{{.Driver}} {{.DockerRootDir}}'` to start or reuse the project daemon and check its driver and data path without building an image.

- With `--storage-driver auto` (default), new stores try `overlay2` first. Recognized network filesystems start with `fuse-overlayfs`. If Docker rejects a driver, setup tries the next one in the order `overlay2` → `fuse-overlayfs` → `vfs`. Missing FUSE support skips the middle step.
- All attempts use the same directory, either the project's `.runtime/` or the path you choose with `--storage-dir DIR`. Setup never switches disks or connects to system Docker automatically. VFS copies layers, so full builds can take longer and require much more space.
- Existing stores reuse their driver. To select a different one, choose a fresh directory and pass `--storage-driver overlay2`, `--storage-driver fuse-overlayfs` or `--storage-driver vfs`. Explicit choices disable fallback. A full disk or unrelated startup error stops setup.

## Devices, diagnostics and build modes

```bash
./setup.sh -p docker --doctor
./setup.sh -p docker --name npu -o ubuntu2404 -m slim
./setup.sh -p docker --name npu --check-cann
./setup.sh -p docker --name npu --check-ascend
./setup.sh -p docker --name custom -m slim --device /dev/dri/renderD128
./setup.sh -p docker --name npu --save npu.tar
```

- Creation and replacement detect Ascend, CANN, NVIDIA and SSH public keys by default. Preview local detection with `-c`. Starting, restarting or inspecting existing containers leaves their configuration unchanged.
- **New containers default to privileged mode on NVIDIA GPU, Ascend NPU and CPU-only hosts.** Use trusted images only. Pass `--no-privileged` to disable it. Device selectors such as `--gpu none` and `--ascend none` control runtime configuration only. Privileged Docker can access all host devices.
- `--ascend-runtime auto` uses manual read-only driver mounts on privileged Docker and prefers a registered `ascend` runtime on unprivileged Docker. Override with `native` or `manual`. Project Docker registers the installed runtime on startup.
- `--cann auto` mounts an available host toolkit at `/usr/local/Ascend/ascend-toolkit` read-only, including for compilation without devices. Use `--cann host` to require the toolkit or `--cann none` to skip it. Repeat `--device` for additional local nodes.
- Login shells load the CANN environment. For direct Docker exec shells run `source /usr/local/Ascend/ascend-toolkit/set_env.sh`. Install frameworks such as torch_npu separately.
- `dc check-cann npu` compiles and links the [ACLNN example](../tests/ascend-add.cpp) as sheen inside the container. `dc check-ascend npu` additionally runs vector addition on logical NPU 0 and verifies 6, 8, 10, 12. Only the second check verifies computation. For driver errors 87 or -8020, confirm allocation with the administrator and consult [Huawei’s troubleshooting guide](https://www.hiascend.com/document/caselibrary/detail/topic_0000002238354198).
- `--check-ascend` and its alias `--check-ascend-root` run as container root. Use only in trusted environments. `--check-ascend-user` runs the same computation as `sheen` without automatic elevation. Component reports and `--check-cann` also use `sheen`. Membership in the sudo group permits administrative commands through sudo while login sessions retain the user's UID.
- `--doctor` works offline. Add `--check-network` for external probes. Named `--save` and `--push` verify the original source. Pass `--image REF` explicitly if tags have changed.
- Slim includes SSH, Git, GCC/G++, CMake, Make and system Python. Minimal retains additional development libraries. Optional Full tools are best effort unless `--strict-tools` is set at build time. On new running images use `--components` to check actual availability and `--repair-tools` to retry missing Full home downloads. Rebuild for system tools. Existing homes override image defaults.
