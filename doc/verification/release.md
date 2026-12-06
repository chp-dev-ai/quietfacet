# QuietFacet 发布验收

首轮本地候选包使用 Apple M5、macOS 27.2.1（26B131）、Swift 6.4.2、SDK 27.2 和外接 Dell P2419H。构建使用 Command Line Tools、SwiftPM 和临时签名。各轮测试数量、资源读数和包体积均为当时的记录。

| 验收范围 | 记录 |
| --- | --- |
| 构建、签名、分发和发布资源预算 | 本页的[复跑](#复跑)、[发布包](#发布包)和[待验收清单](#待验收) |
| 产品回归、macOS 系统探针和外接屏音频 | [macOS 27 原生能力与产品验证](macos-27.md) |

## 复跑

```sh
./Scripts/build-app.sh
swift test --disable-xctest -Xswiftc -load-plugin-library \
  -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
./Scripts/check-lifecycle.sh
./Scripts/check-lifecycle.sh --visual
./Scripts/check-lifecycle.sh --login-item
./Scripts/check-offline-ocr.sh
./Scripts/package-release.sh --local
```

构建生成 `.build/Products/QuietFacet.app`，内含产品 Finder Sync 扩展。具有 Apple 签名身份和对应 App Group 时，通过 `QUIETFACET_SIGN_IDENTITY` 和 `QUIETFACET_APP_GROUP` 指定签名及 Team ID 前缀组。打包脚本由内到外签名并校验嵌套代码。

重新部署到系统或用户的“应用程序”目录后，首次启动会检查系统显示器 ICC 目录。仅将 QuietFacet 历史虚拟屏生成、且未对应在线屏幕或已注册描述文件的 ICC 移到废纸篓。成功后记录本次安装，检查失败则在下次启动重试。

## 待机资源

本地临时签名 Release 样包以后台模式运行 300 秒，主程序与 Finder 扩展均在采样窗口内运行。

| 指标 | 实测 | 首轮预算 |
| --- | --- | --- |
| 合计 CPU 时间增量 | 0.06 秒，约单核 0.02% | 0.6 秒，单核 0.2% |
| 采样末尾合计 physical footprint | 20.19 MiB | 50 MiB |
| 当时 `.app` 实际磁盘占用 | 1668 KiB（约 1.63 MiB） | 15 MiB |

采样使用 `ps` 与系统 `footprint`。连续 20 帧验收器通过 `./Scripts/build-capture-acceptance.sh --stress` 构建，核对每帧像素，并记录前后和峰值内存。首次启动时该验收包等待独立屏录授权。报告位于 `.build/StressAcceptance/capture-stress-results.json`。WindowServer 空跑对照和 5K 峰值仍待测。

## 发布包

本地 arm64 Release 主程序与沙盒 Finder Sync 通过严格嵌套签名校验。使用 `otool -L` 核对了 AppKit、Finder Sync、ScreenCaptureKit 和 Vision 依赖。

`./Scripts/package-release.sh --local` 生成 `.build/Distribution/QuietFacet-0.1.0-local.zip`。解包后通过主应用和内嵌扩展的严格嵌套签名检查，主程序为 arm64，直接依赖包含 AppKit、Core Graphics、ScreenCaptureKit 和 Vision。核对包内文件和链接依赖，界面均使用原生 AppKit。本轮解包磁盘占用 2004 KiB，ZIP 占用 604 KiB。

`./Scripts/package-release.sh --local-dmg` 构建与 CI 同类的本地临时签名 DMG。DMG 安装后的正式分发验收见下节。

`./Scripts/package-release.sh --notarize` 使用 `QUIETFACET_SIGN_IDENTITY`、`QUIETFACET_APP_GROUP` 和 `QUIETFACET_NOTARY_PROFILE`，依次检查 Developer ID 签名、提交公证、验证接收状态、装订并运行 Gatekeeper 检查。本机缺少可用 Apple 签名身份，尚未提交公证。 [Apple 公证流程](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 待验收

- **截图与资源**：验收 App 的六种模式已通过真实取帧。待复验生产包屏录授权、跨应用物理快捷键、选择浮层、真实右键菜单展开时取帧、混合缩放多屏、外部应用滚动长截图及真实 OCR 复制。资源项包含连续截图、5K 峰值、滚动截图峰值、WindowServer 空跑对照及含扩展的待机占用。
- **访达**：本地产品包已通过「文稿」中的 Terminal、纯文本和 Word 菜单动作。待按正式签名包复验各目标目录和壁纸层右键点击、授权 App Group 双向通信、一次性请求接力、书签跨次启动及外置卷创建。临时签名写入受保护组容器被拒。 [访达产品真机记录](macos-27.md#finder-真机右键验收) · [App Group 签名探针](macos-27.md#app-groups-双向通信)
- Pages、Numbers、Keynote 与 WPS 三种本机格式需要真实原生模板及对应应用的打开和编辑验收。当前这六种格式在设置中显示为不可用。三个 OOXML 测试副本的打开和编辑锁已核对，实际修改后保存仍待验收。
- 系统 Terminal 已确认路径。系统 Terminal 的窗口／标签页行为与其余六种终端的版本仍待真机验证，未验证的终端保持不可用。
- **显示控制**：本地包已验证内建屏 `uniformity2D` 和时序抖动的驱动写入、读回及恢复。正式支持矩阵仍待验证面板实际输出、唤醒及重连。继续覆盖多屏亮度键目标切换、热拔插与第三方键盘映射，验证独立分数刷新率、物理强制 HDR 信号及回退、ICC 导入和跨设备配置隔离。 [显示控制探针和真机结果](macos-27.md#当前真机结果) · [外接显示控制验收](macos-27.md#外接显示控制验收)
- **外接屏音频**：仅输出驱动已在 LEN-A570-B-C 的 DisplayPort 连接通过实体键、拔插和短时睡眠。待在更多设备和连接上复验设备选择、路由恢复及可听播放，测量长时间时钟漂移，并复验仅输出驱动在深度睡眠后的首声，以及物理媒体键与全屏组合。 [外接显示器音频三轮实测](macos-27.md#外接显示器音频验证) · [物理音量键与全屏组合的验证范围](macos-27.md#len-a570-b-c-重连验收)
- **登录与分发**：待实测真实注销和重新登录。Developer ID 签名、授权 App Group、应用及音频安装器公证、干净环境 Gatekeeper 属于正式发布验收。
