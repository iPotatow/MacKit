# MacKit 1.0.0

面向 Apple Silicon、macOS 15 及以上的 SwiftUI 工具箱。应用标识为 `com.ipotatow.MacKit`。

- 系统工具支持在窗口内选择或拖入已确认可信的应用、查看 Gatekeeper 状态、管理系统偏好和恢复记录。默认关闭放行后自动启动。
- 下载管理支持小红书、抖音、任务队列、历史记录和平台设置。
- 照片工具包含照片整理和 EXIF 编辑。
- 设置页集中管理外观、更新、下载引擎和系统工具。语言选择仅影响系统工具。

## 构建

在 Apple Silicon Mac 上安装 Xcode 及 uv，选择 Xcode 命令行工具后在项目根目录运行以下命令。完整打包需要联网获取 Python 和固定版本的引擎。

```sh
swift test
bash script/test_preferences.sh
bash script/test_exif.sh
python3 -m unittest discover -s Bridge/tests
python3 script/test_release_tools.py
bash script/package_app.sh
open dist/MacKit.app
```

GitHub Actions 的 main 推送执行测试、打包和启动检查。公开更新需要可访问的 GitHub Release。应用沿用 SYDownload 图标。MacKit 使用独立的数据目录，不自动迁移旧版 Cookie、历史或系统偏好恢复记录。保留原应用以便恢复之前的操作。

## 来源

系统工具改编自 [GatePass](https://github.com/iPotatow/GatePass/tree/eb13cdff07646ee1fe07cc4b4503b44fe40df86d)，授权见 LICENSE-GatePass。下载、照片、界面和构建脚本改编自 [SYDownload](https://github.com/iPotatow/SYDownload/tree/71af57a044d15bba33ee9daf2f2a90ea212cef35)。整合时修改了导航、设置、应用标识、存储路径和更新源。
