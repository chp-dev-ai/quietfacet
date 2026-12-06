# QuietFacet（方寸仪）

简体中文 · [English](README.en.md)

QuietFacet 是一款面向 Apple 芯片 Mac 的原生 macOS 工具，把截图、访达快捷操作和显示器控制集中在一个应用里。应用与访达扩展使用 Swift，应用界面使用 AppKit。截图和文字识别均在本机处理。

[下载 macOS 安装包（Apple 芯片）](https://github.com/chp-dev-ai/quietfacet/releases/latest) · [所有版本](https://github.com/chp-dev-ai/quietfacet/releases)

## 为什么开发 QuietFacet

换成 MacBook 做主力开发机后，几个小麻烦变成了每天都会碰到的问题。我用一台联想一体机当外接屏，接上笔记本后，一体机的扬声器用不了，屏幕亮度也调不了。写代码时，我还习惯在桌面上随手新建文件，或者从当前目录打开终端。截图更是每天都要用的功能。

这些需求原来靠 BetterDisplay、NewFile、Shortcul 和 eqMac 几款软件搭着用。以前主要在 Windows 上开发，偶尔用 Mac，倒也无所谓。换成每天用 MacBook 之后，为几件小事装好几款工具，就觉得有点烦了。

于是我花了半天，敲了个小工具，把自己天天用到的功能放到一起。我也希望它平时尽量少占系统资源，需要时顺手就能用。QuietFacet 就是这么来的。

## 功能

- **截图**：在「截图」设置中为区域截图、窗口截图、全屏截图、固定尺寸、上次区域和延时全屏配置快捷键。截图编辑器支持标注、本机中英文 OCR、置顶贴图和保存 PNG，工具栏右侧的勾号用于复制成片。可滚动的选区可从工具栏发起滚动长截图。
- **访达右键操作**：启用 QuietFacet Finder 扩展后，可在受支持的文件夹中右键新建纯文本、Markdown、Word、Excel 或 PowerPoint 文件，也可以在对应目录打开 Terminal 或拷贝路径。「访达」设置可预览菜单，并选择要显示的操作和模板。
- **外接屏亮度与音量**：在「显示」中为兼容的外接屏开启亮度键控制后，F1 调暗，F2 调亮。音量可通过面板滑条或受支持的音量媒体键调节。支持 DDC/CI 的连接可以调节硬件音量，其他兼容设备可安装并启用音频组件，获得软件音量控制。
- **外接屏 HiDPI 与显示模式**：可为外接屏单独开启并记住 HiDPI 偏好，切换分辨率和刷新率。兼容设备还可调节连接色彩模式、ICC 颜色描述文件、HDR 和时序抖动。可用选项取决于显示器、连接方式和系统版本。详见[显示器配置设计](doc/design/display-configuration.md)和[真机验收记录](doc/verification/macos-27.md)。
- **主窗口与菜单栏**：主窗口包含「截图」「访达」「显示」「通用」四页。可设置界面语言、外观、登录时启动和截图后的动作。菜单栏可快速调整亮度、音量和分辨率，关闭设置窗后仍可使用全局快捷键。

## 界面预览

[打开交互原型](doc/design/interaction-prototype.html)，可试用四页设置、截图与标注、访达右键和菜单栏显示控制。原型使用示例数据模拟系统操作。也可直达[菜单栏面板](doc/design/interaction-prototype.html#quick-menu)、[截图编辑器](doc/design/interaction-prototype.html#quick-capture)或[访达打开终端](doc/design/interaction-prototype.html#finder-terminal)。

<details>
<summary>查看基于当前 AppKit 构建的两张设计图</summary>

![主设置窗口的通用页，显示四页侧栏和软件版本](doc/design/settings.png)

![主要操作界面，包含区域截图与标注、访达偏好设置和菜单栏显示控制](doc/design/workflows.png)

</details>

主窗口的「显示」页集中展示外接屏的 F1/F2 亮度控制、音量滑条、分辨率和 HiDPI 选项。

![QuietFacet 中文主窗口的显示页，可见外接屏亮度、音量和 HiDPI 控件](doc/images/main-window.png)

截图编辑器由当前 AppKit 界面渲染，画布使用测试素材。

![当前截图编辑器的选区、样式设置与操作工具栏](doc/images/capture-editor.png)

在临时文件夹的空白处右键，可看到 QuietFacet 提供的「在 Terminal 中打开」「拷贝路径」和「新建文件」。

![访达实际右键菜单，展开的新建文件子菜单显示纯文本、Markdown、Word、Excel 和 PowerPoint](doc/images/finder-context-menu.png)

展开菜单栏中的显示控制面板，可查看当前显示器的亮度、音量、分辨率、刷新率及色彩选项。

![实际显示控制面板，显示亮度、音量、分辨率、刷新率和色彩选项](doc/images/display-controls.png)

## 从源码运行

需要 Apple 芯片 Mac、macOS 27 或更新版本，以及提供 Swift 6.4 和 macOS 27 SDK 的 Command Line Tools 或 Xcode 27。项目通过 SwiftPM 构建，使用 Swift 6 语言模式。

在仓库根目录运行：

```sh
./Scripts/build-app.sh
open .build/Products/QuietFacet.app
```

脚本构建 arm64 Release 应用，嵌入 Finder Sync 扩展并随包提供音频组件安装包，默认使用临时签名。首次使用截图功能时，按系统提示授予屏幕录制权限。使用访达右键菜单前，在系统设置中启用 QuietFacet 的 Finder 扩展。

## 测试与 CI

使用完整 Xcode 工具链时，在仓库根目录运行：

```sh
swift test --disable-xctest
```

仅使用 Command Line Tools 时，按当前验收基线显式加载 Swift Testing 宏插件：

```sh
swift test --disable-xctest -Xswiftc -load-plugin-library \
  -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
```

[GitHub Actions 工作流](.github/workflows/ci.yml)在推送、拉取请求或手动触发时，使用 GitHub 托管的 arm64 `xcode-27` runner 和 Xcode 27.2 执行 Swift 测试、应用打包及嵌套签名校验。托管 runner 跳过两项调用真实 Vision 的 OCR 集成测试，上面的本地命令仍会运行这两项。屏录授权、访达菜单、物理快捷键、外接显示器兼容性和发布签名按[真机验收记录](doc/verification/macos-27.md)中的流程验证。

## GitHub Releases

CI 测试通过后会构建并校验 macOS arm64 DMG。每次成功运行的 `QuietFacet-<版本>-local.dmg` 都可直接从 Actions 产物中下载。打开 DMG 后，可将 `QuietFacet.app` 拖入「应用程序」。应用内嵌访达扩展和音频组件安装包。

推送与应用版本一致的 `vMAJOR.MINOR.PATCH` 标签后，CI 会在 GitHub Releases 发布同名版本并附上 DMG。当前自动发布的包使用临时签名，尚未通过 Apple 公证。可用 `./Scripts/package-release.sh --local-dmg` 在本机构建同类安装包。正式分发流程见[发布包验收](doc/verification/release.md#发布包)。

## 项目文档

- [需求设计](doc/requirements.md)与[界面图说明](doc/design/prompts.md)
- [逻辑设计](doc/design/logic-design.md)与[开发设计](doc/design/development-design.md)
- [开发计划](doc/development-plan.md)与[发布验收](doc/verification/release.md)
