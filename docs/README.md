# 📚 Documentation / 文档

Welcome to the dev-container documentation!  
欢迎查阅 dev-container 文档！

## 📖 Available Documents / 可用文档

### Getting Started / 快速开始
- **[QUICKSTART.md](QUICKSTART.md)** - Quick start guide in 3 steps (English & 中文)
  - 3步快速开始指南（双语）

### Configuration & Examples / 配置与示例
- **[EXAMPLES.md](EXAMPLES.md)** - Detailed configuration examples and use cases
  - 详细的配置示例和使用场景

## 🔗 Main Documentation / 主要文档

For the main documentation, please refer to the project root:
主要文档请参考项目根目录：

- **[../README.md](../README.md)** - Complete English documentation
  - 完整英文文档
  
- **[../README.zh-CN.md](../README.zh-CN.md)** - Complete Chinese documentation
  - 完整中文文档

## 📋 Document Structure / 文档结构

```
dev-container/
├── README.md                    # Main documentation (English)
├── README.zh-CN.md              # Main documentation (Chinese)
├── Dockerfile                   # Container image configuration
├── setup.sh                     # Setup script
├── scripts/
│   ├── environments.sh          # Container ownership and rollback
│   ├── storage.sh               # Project cache and disk usage
│   ├── dc                       # Optional CLI
│   ├── devices.sh               # Ascend and generic devices
│   ├── doctor.sh                # Host diagnostics
│   ├── gpu.sh                   # NVIDIA selection
│   ├── runtime.sh               # Host runtime and storage management
│   ├── set_proxy.sh             # User proxy helper
│   └── container/               # Shared by Docker and Podman
│       ├── components.sh
│       ├── configure-sources.sh
│       ├── install-conda.sh
│       ├── install-zsh-extras.sh
│       ├── zshrc
│       ├── ssh-loginuid.py
│       ├── centos-packages.sh
│       ├── ubuntu-packages.sh
│       └── entrypoint.sh
└── docs/                        # Additional documentation
    ├── README.md                # This file
    ├── EXAMPLES.md              # Configuration examples
    └── QUICKSTART.md            # Quick start guide
```

## 🤝 Contributing / 贡献

Found an issue or want to improve the documentation?  
发现问题或想改进文档？

Feel free to:
欢迎：
- Open an issue / 提交问题
- Submit a pull request / 提交 PR
- Suggest improvements / 提出改进建议

---

**Note:** All documentation is actively maintained and kept up-to-date with the latest features.  
**注意：** 所有文档都在积极维护中，并与最新功能保持同步。
