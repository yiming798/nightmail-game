# macOS 原生构建

这些工具只操作构建快照和本目录，不修改主场景、玩法或美术。

使用 Godot 4.5.1 官方编辑器。默认路径是项目上层的 `tools/engine-cache/Godot.app/Contents/MacOS/Godot`；其他路径可传 `--godot`。

```sh
python3 godot/tools/fetch_macos_template.py
python3 -m pip install --target godot/tools/vendor fonttools==4.69.1
python3 godot/tools/package_macos.py --subset-fonts
```

模板下载只读取固定官方导出模板 ZIP 中的 macOS 成员，保存校验与来源；不安装全局模板。字体依赖只供构建使用，不进入游戏包。不需要字体精简时，可省略安装和 `--subset-fonts`。

每次构建输出到 `godot/tools/releases/<UTC时间戳>`：

- `.app` 与 macOS ZIP：官方 release 模板、Universal2、本地 ad hoc 签名。
- `Godot-project.zip`：原始项目源码与构建脚本；保留完整字体，方便继续编辑。
- `build-manifest.json`：源文件、模板、二进制、PCK、ZIP 的 SHA256，验证范围和构建标记。
- `resource-manifest.json`：PCK 资源名、大小、完整性审计。
- `font-subset-report.json`：使用精简字体时的全部必需字符、字体哈希与缺字检查。
- `logs/`：导入、导出、签名、架构、独立运行日志。

开发包默认 `development_snapshot`，窗口标题和 bundle ID 含构建编号，防止多个快照被系统或测试工具混淆。游戏进度仍由项目自己的 `user://` 配置管理。正式冻结时使用：

```sh
python3 godot/tools/package_macos.py --subset-fonts --release-label release_candidate
```

候选标记只说明构建用途，不代表完成验收。120 帧无界面运行仅证明启动；真实窗口主线、存档恢复、文字与声音还需独立试玩。最终包未经 Apple 公证，不应声称任意 Mac 都能无提示运行；工具不关闭或绕过系统安全措施。

若已有 PCK 需要单独审查：

```sh
python3 godot/tools/audit_pck.py /完整路径/game.pck --output /完整路径/resource-manifest.json
```

脚本检测到测试资源、损坏内容、截断目录或不支持的加密/稀疏格式会停止。`.godot/imported` 是导出后的必要资源，并非误打包编辑器缓存。

完整制作与验收矩阵见 `docs/GODOT-PRODUCER.md`。
