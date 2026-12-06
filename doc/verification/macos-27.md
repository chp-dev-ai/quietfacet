# macOS 27 原生能力与产品验证

对应 [P00 系统探针](../development-plan.md#p00-工具链与系统探针) 和 [P07 显示开关与恢复](../development-plan.md#p07-显示开关与恢复r07)。当前 Swift Package 提供独立的纯 AppKit 显示面板和 IOKit 探针。

本页按功能收录系统探针和产品候选包实测。打包、签名和资源预算见[发布验收](release.md)，后续验证统一记录在[待验收清单](release.md#待验收)。

## 目录

- [显示](#显示)
- [音频](#音频)
- [访达](#访达)
- [截图](#截图)
- [界面回归](#界面回归)

## 显示

### 本地构建与探针

```sh
Scripts/build-display-app.sh
swift run -c release QuietFacetDisplayProbe list
```

构建脚本输出临时签名的 `QuietFacet.app` 路径。打开该应用可查看显示设置和菜单开关。探针的 `list` 只读，并输出在线、可以匹配到驱动服务的设备和当前属性。

`verify <registry ID> <enableDither|uniformity2D>` 会短暂切换指定设备的一项属性，读回并恢复原值。它会先保存恢复记录。若验证中断且留下记录，连接原设备后执行 `swift run -c release QuietFacetDisplayProbe restore`。探针与应用共用一把写入锁，运行写入探针前须退出应用。

探针输出的 `supportCandidate` 记录驱动读写结果对应的配置。通过 [首发验证条件](../design/development-design.md#stillcolor-显示控制边界) 后，将该配置加入 `Sources/App/Displays/DisplaySupport.json`。

### 当前真机结果

| 项目 | 设备与系统 | 结果 |
| --- | --- | --- |
| `enableDither` 写入、读回和恢复 | Mac17,2（Apple M5），macOS 27.2.1（26B131），Dell P2419H，HDMI，Apple Swift 6.4.2，Release 探针 | 原值 `false`，写入并读回 `true`，恢复并独立读回 `false`。面板实际输出、休眠唤醒和拔插重连待测。 |
| `uniformity2D` 外接屏限制 | 同上 | 探针拒绝写入，独立读回显示状态保持原样。 |
| 内建屏时序抖动与 `uniformity2D` | Mac17,2（Apple M5），macOS 27.2.1（26B131），内建 Liquid Retina XDR，vendor 1552／product 41054，IOMobileFramebufferShim | 两项均从 `true` 写入 `false`，读回一致，恢复后独立读回 `true`。 |
| AppKit 显示面板 | 本地 arm64 Release 应用，临时签名 | 本地候选包从 `Resources/LocalDisplaySupport.json` 加载上述两项内建屏支持记录。已在安装包的「显示」页分别关闭并恢复两项驱动属性。正式发布矩阵等待面板实际输出与睡眠唤醒验收。 |
| 双屏入口与 ICC | 内建屏幕与 DELL P2419H 同时在线 | 依次验证菜单锚点和设置窗口所在屏幕、手动换屏、菜单内预览并撤销分辨率。安装包首次打开「显示」页时约 0.7 秒读到完整界面，ICC 描述文件列表可用。 |
| HDR 档位与驱动提示 | 内建 Liquid Retina XDR 与 DELL P2419H | 激活内建屏时通过读回隐藏已支持能力的提示。戴尔的现有连接读回 3 个 SDR、0 个 HDR 档位，设置页说明该限制。已用测试数据验证普通 HDR 和需许可的强制 HDR 选项。 |

### 自动化回归

通用 Swift Testing 命令见[候选包复跑](release.md#复跑)。显示回归覆盖两项开关隔离、未验证配置和外接亮度补偿的写入限制、原值持久化、设备替换、读回失败、恢复和模拟唤醒后的重应用。

### 外接屏亮度与 F1/F2

2026-12-03 在 Apple M5、macOS 27.2.1（26B131）、LEN-A570-B-C 单外接屏上验收。安装本地 arm64 Release 包，退出 BetterDisplay。QuietFacet 在「显示」设置页报告接管成功。设置页通过 DDC/CI 读回实际背光，启用后的新读数按物理屏幕身份保存。

| 验证项 | 实测 |
| --- | --- |
| 亮度键接管 | 检查系统映射，显示器减亮用法由 QuietFacet 接到 F1 降低动作，增亮用法接到 F2 提高动作。实机记录背光从 48% 到 54%，随后从 54% 到 48%、42%。退出时核对 QuietFacet 添加的映射消失。 |
| 「屏幕亮度」浮窗 | 目标屏逻辑尺寸为 1920 × 1080，观察到浮窗尺寸 252 × 72，左上角为 (834, 48)，位于菜单栏下方水平居中。最终版使用 AppKit 的透明 Liquid Glass。 |
| 零亮度与恢复 | 读回 0% 时，窗口服务器记录 QuietFacet 在第 1000 层覆盖完整 1920 × 1080 显示区域。恢复到测试前的 12% 后，遮罩消失。后续正亮度命令可恢复普通显示。 |
| 自动化 | 共 35 项测试通过，新增 DDC 响应校验、亮度范围钳制和媒体键方向测试。 |

2026-12-06 在同一外接屏与 macOS 版本上复测 AULA S99 Pro 蓝牙键盘。旧版在键盘重连后仍枚举到断开前的服务，新的键盘服务缺少亮度映射。修复版每次接管和清理时重新枚举，并在读写期间持有对应的 HID 客户端。用户断开并重连键盘后，在其他应用前台验证 F2 调亮、F1 调暗。系统读回确认退出时移除该键盘的六条亮度映射，重新运行后恢复映射。Swift 测试共 59 项通过。

### 外接显示控制验收

「显示」设置页与菜单栏「显示器」入口共用一份状态。亮度支持硬件、组合和软件调暗。音量优先读写 DDC/CI 硬件控制，可用时也能调节当前屏对应的 QuietFacet 虚拟输出。分辨率、HiDPI、刷新率和连接色彩切换以会话事务提交，未确认时在 15 秒后回退。颜色描述文件由 ColorSync 读写。

以下步骤用于复现各设备的读回与回退结果。

1. 确认目标屏识别，记录系统模式、连接刷新率、当前色彩和 ICC 以及背光和音量读数。
2. 调节亮度和音量并恢复原值。分别核对硬件与软件来源、F1/F2 亮度反馈和 0% 撤下黑色遮罩的路径。
3. 切换分辨率、HiDPI、刷新率和连接色彩，每项检查实际读回、确认保留和超时回退。只有 Core Graphics 枚举为可切换模式的分数刷新率可以选择，独立连接层时序的语义及切换接口仍需核对。
4. 选择或导入 ICC，通过系统读回并复原。配置写入后模拟重启、唤醒、断开及重新连接。同型号多屏需要分别确认身份与作用范围。
5. 在提供 HDR 候选档位的屏上验证允许开关、档位显示、正常模式回退和超时恢复。连接仅报告 SDR 时记录该设备的 HDR 能力边界。YCbCr 档位编号与实际色度采样的对应关系也在该轮采集。 [连接色彩与强制 HDR 研究](../research/connection-modes.md)

#### LEN-A570-B-C 重连验收

2026-12-03，Apple M5、macOS 27.2.1（26B131），通过本地签名候选包和独立的 Core Graphics、SkyLight、IOAV、ColorSync 只读探针核对。外接屏是唯一在线显示器。

| 项目 | 真机结果 |
| --- | --- |
| 分数刷新率 | 名义 100 Hz 的实际输出为 2560 × 1440、99.97412 Hz。用候选包的 Core Graphics 适配器选择 1600 × 900、1×、名义 60 Hz 后，读回实际链路为 2560 × 1440、59.95055 Hz。Core Graphics 只枚举 60/100 Hz，无法独立选择驱动报告的 59.94/59.95 Hz。 |
| 连接色彩 | 在名义 100 Hz 下，原生菜单的两档分别读回为 YCbCr 4:4:4 和 4:2:2，均为 8-bit SDR 有限范围。4:4:4 超时回退到 RGB，4:2:2 确认保留后手动恢复 RGB。后续包显示实际采样名称。 |
| 强制 HDR | 60 和 100 Hz 下 SkyLight 均只提供三项 8-bit SDR，普通 HDR 支持与启用读数都为否。该屏的 12-bit PQ 驱动条目标为虚拟，尚无已验证的物理输出事务。菜单显示当前连接无可用强制 HDR 档位。实际 HDR 信号及回退待在提供 HDR 档位的连接验证。 |
| 1920 × 1080 HiDPI | 验收起点为逻辑 1920 × 1080、渲染 3840 × 2160、100 Hz。从适配器切到 1× 低分辨率后，原 HiDPI 档从系统设置和 Core Graphics 消失。已恢复逻辑 1920 × 1080、100 Hz、RGB 和原 ICC，当轮渲染为 1920 × 1080。代码在预览期间保留原生模式对象并检查恢复结果。本连接后来恢复的 2× 档位见[后续复测](#显示页与-1920--1080-hidpi-复测)。 |
| ICC | 候选包最初用主机字节序解析 ColorSync 返回的头部，因此错误拒绝系统 RGB 描述文件。改为验证 ICC 文件的原始字节后，ColorSync 适配器切换 Display P3、读回及恢复 sRGB IEC61966-2.1 均通过。描述文件导入待测。 |
| 亮度与音量 | 硬件背光滑条从 36% 调到 42%，设置页读回后恢复 36%。QuietFacet 虚拟输出的 Core Audio 音量由 37.5% 改到 43.75%，设置页实时更新为 43.75%，随后独立读回及设置页均恢复 37.5%。物理媒体键与全屏组合仍需联测。 |
| 菜单布局 | 签名生命周期验证通过状态栏入口、前三条滑条的顺序，以及附加选项默认折叠和展开。通过面板截图核对控件和数值排版。 |
| 配置记忆 | 验证了单屏色彩确认保留和 RGB 恢复。睡眠、再次热拔插和不同屏幕之间的配置隔离待测。 |


#### 显示页与 1920 × 1080 HiDPI 复测

在同一台 LEN-A570-B-C 上，已安装版本的硬件亮度从 36% 改为 40%，读回后恢复 36%。刷新率通过设置页选择 60 Hz 后进入确认流程，回退后读回 100 Hz。修订版保留标题未变的下拉菜单项，并在缺少对应 HiDPI 档位时显示具体模式和刷新率。自动化共 41 项通过。

08:29 安装的 1.0 配置适用于实体屏型号 `30ae:e499`。重启后，08:34:15 的 WindowServer 日志已枚举 1920 × 1080、2×、60 Hz 和 100 Hz，早于 BetterDisplay 启动。实际读回逻辑 1920 × 1080、渲染 3840 × 2160、线缆输出 2560 × 1440，名义刷新率 100 Hz。08:51 安装 1.1 配置，保留原条目并加入 4096 × 2304 和 5120 × 2880 渲染档。重启后，Core Graphics 枚举 2048 × 1152 HiDPI 的 60 Hz 和 100 Hz，当前模式读回 4096 × 2304、100 Hz。2560 × 1440 HiDPI 的两个刷新率由 WindowServer 生成，记录带有 `0x00200000` 标志，公开目录未列出。分别通过会话内原生显示配置预览 60 Hz 和 100 Hz，均读回 5120 × 2880，并成功恢复 2048 × 1152 HiDPI、100 Hz。 安装新版 QuietFacet 后，设置页列出两个新增尺寸的 60 Hz 和 100 Hz HiDPI 档。通过应用共用的显示适配器再次切换和恢复均通过，自动化共 42 项通过。 [HiDPI 配置依据](../research/hidpi-feasibility.md#len-a570-b-c-原生缩放配置)

连接 DELL P2419H（`10ac:d0da`，macOS 构建 `26B131`）时，Core Graphics 为 1920 × 1080 · 60 Hz 只列出 1×。WindowServer 的原生模式表还包含同尺寸和刷新率的 2× 档。QuietFacet 的显示适配器实测可枚举并切换该档，读回逻辑 1920 × 1080、渲染 3840 × 2160、60 Hz，再恢复原 1× 档。此项验证无需安装系统覆盖或重启。验证范围是该屏的 60 Hz 档。

同一台 DELL P2419H 通过应用的显示配置控制器验证按屏记忆 HiDPI。关闭开关会预览同尺寸同刷新率的 1×，取消后保留 2×。从 1920 × 1080 HiDPI 切到只有 1× 的尺寸并确认后，重新加载配置仍读到开启偏好。分辨率列表中 1920 × 1080 只出现一次，选回时自动读到 3840 × 2160 渲染和 60 Hz。测试结束恢复开始时的模式。

#### DELL P2419H HiDPI 档位与刷新率逐项复测

macOS `26B131`，DELL P2419H `10ac:d0da`。逐项从 1× 切到 2×，核对 Core Graphics 的逻辑尺寸和渲染尺寸，并从物理连接读回切换前后的刷新率。每项结束后恢复 1920 × 1080 HiDPI · 60 Hz。对旧有的 25 个尺寸和刷新率组合，安装戴尔屏专用缩放配置前通过 20 项，重连加载配置后通过 21 项。新配置还提供 1152 × 864 HiDPI 的 50 Hz 和 60 Hz，以及 1280 × 1024 HiDPI 的 50 Hz，三项均完成物理连接读回与恢复。

| 桌面尺寸 | 原有档位通过的刷新率 | 新增并通过的 HiDPI 刷新率 | 原有档位暂无 2× |
| --- | --- | --- | --- |
| 800 × 600 | 50、60 Hz | | 75 Hz |
| 960 × 540 | 50、60 Hz | | |
| 1024 × 576 | 50、60 Hz | | |
| 1024 × 768 | 50、60 Hz | | 75 Hz |
| 1152 × 864 | | 50、60 Hz | 75 Hz |
| 1280 × 720 | 50、60 Hz | | |
| 1280 × 960 | 50、60 Hz | | |
| 1280 × 1024 | 60 Hz | 50 Hz | 75 Hz |
| 1344 × 756 | 50、60 Hz | | |
| 1344 × 1008 | 50、60 Hz | | |
| 1600 × 900 | 50、60 Hz | | |
| 1920 × 1080 | 50、60 Hz | | |

QuietFacet 的分辨率列表按桌面尺寸去重。保留同尺寸 75 Hz 时使用 1×，HiDPI 偏好继续有效。切到有对应 2× 模式的刷新率后自动启用。

对四个缺失的 75 Hz 档位，物理屏均可读回 1× 和 75 Hz。临时虚拟屏探针尝试建立对应的 2×、75 Hz 模式，未能读回可用模式，因此无法验证 75 Hz 镜像。测试退出后实体屏恢复 1920 × 1080 HiDPI · 60 Hz。

#### DELL P2419H 四个 75 Hz HiDPI 补充档位

在 macOS `26B131` 上，将虚拟源的创建和镜像配置放在不同进程后，能读到四组有效的 2× · 75 Hz 模式。直接开始镜像时实体屏回到 60 Hz。镜像建立后再次单独设置实体屏的输出模式，才能保留 75 Hz。QuietFacet 分别校验虚拟源模式和物理链路时序。

| 桌面尺寸 | 渲染尺寸 | 物理链路读回 |
| --- | --- | --- |
| 800 × 600 | 1600 × 1200 | 75.000 Hz |
| 1024 × 768 | 2048 × 1536 | 75.000 Hz |
| 1152 × 864 | 2304 × 1728 | 75.000 Hz |
| 1280 × 1024 | 2560 × 2048 | 75.000 Hz |

逐项走过 QuietFacet 的 HiDPI 开关、取消预览、确认和关闭开关。取消和关闭回到同尺寸的 1× · 75 Hz。应用的屏幕列表仍显示实体屏，每个分辨率占一行。签名包还验证了 1280 × 1024 HiDPI · 75 Hz 的保存与重新载入，以及确认超时后回到原来的 HiDPI · 75 Hz。验收结束恢复 1920 × 1080 HiDPI · 60 Hz。

#### DELL P2419H 镜像档位的连接色彩与 ICC

本机 ColorSync 枚举曾返回 121 份 QuietFacet 虚拟 HiDPI 与验收屏的描述文件。应用列表过滤后仍保留 Display P3 和 sRGB。连续创建并关闭三次 1280 × 1024、2×、75 Hz 虚拟屏，三次读回同一显示 UUID，ColorSync 只在第一次生成一份描述文件。

现有四份 Mi TV 档案只有 ICC 生成时间不同。已验证安装包将其合并为一项，按内容保留不同的配置。

在四个 75 Hz HiDPI 档逐项切换实体屏的 8-bit SDR RGB 全范围和 YCbCr 4:4:4 有限范围，并验证 sRGB 与 Display P3 的 ICC 切换和恢复。使用新的读回进程确认 ColorSync 当前描述文件和 Core Graphics 色彩空间都随 ICC 选择变化。每次调整后，虚拟源仍为原尺寸的 2×，实体屏连接层仍读到 75.000 Hz。

通过 QuietFacet 逐档验证连接色彩的确认与取消、ICC 切换与恢复，并连续切换四个尺寸。签名包还验证了 1280 × 1024 下切换或取消连接色彩时保留自定义 ICC，以及重新载入配置时同时恢复 HiDPI、75 Hz、连接色彩和 ICC。验收结束恢复原有显示模式、连接色彩和 ICC。

## 音频

### 外接显示器音频验证

三轮真机测试均于 2026-12-03 在 Apple M5、macOS 27.2.1（26B131）、LEN-A570-B-C 的 DisplayPort 连接上进行。当前产品使用[仅输出驱动](#仅输出驱动模式)。前两轮记录用于追溯虚拟回环原型和早期集成。候选包和分发命令见[发布验收](release.md#复跑)。

#### 初始回环探针

本机可移除的 Swift 探针通过 HAL 插件注册 `LEN-A570-B-C (QuietFacet)`，提供主音量与静音，并把处理后的双声道 48 kHz PCM 写入虚拟回环。AppKit 转发程序使用麦克风权限读取虚拟输入，只向本机实测的显示器设备 UID 写入。音频仅在内存中处理。退出时，若默认输出仍是虚拟设备，会尝试恢复原选择，无法恢复时切换到可用的物理输出。

##### 运行

在项目根目录运行以下命令。安装与移除会弹出 macOS 管理员授权窗口，Core Audio 重载期间播放会短暂停顿。

```sh
Scripts/probe-external-display-audio.sh install
Scripts/probe-external-display-audio.sh run --meter
```

在「控制中心 → 声音」选择 `LEN-A570-B-C (QuietFacet)`。播放一段声音，用滑块和实体音量键调节。菜单栏 `QF Audio` 显示送往显示器的信号峰值。

```sh
afplay /System/Library/Sounds/Glass.aiff
Scripts/probe-external-display-audio.sh status
/usr/bin/log show --last 1m --style compact --predicate 'subsystem == "local.quietfacet.audio-probe"'
```

从 `QF Audio` 菜单退出转发程序，或运行以下命令移除探针驱动。

```sh
Scripts/probe-external-display-audio.sh uninstall
```

##### 本机结果

| 检查 | 结果 |
| --- | --- |
| 控制中心选择 | 已看到虚拟设备与真实 DisplayPort 设备并列，检查时虚拟设备显示为已选中，Core Audio 同时报告它为默认媒体输出。 |
| DisplayPort 输出 | 向虚拟端连续写入 960,000 个测试音帧。转发程序在真实设备的输出回调读到非零峰值，用户现场确认显示器出声。音量为 25% 的一轮测试，物理输出峰值为 0.010625，与发送幅值 0.17 乘以音量标量平方一致。虚拟设备被选为默认输出后，`afplay` 播放的系统音效也到达 DisplayPort。 |
| 系统音量滑块 | 在 macOS 声音设置中直接把输出滑块从 18.75% 调到 33%，系统界面返回 33%，随后恢复到 18.75%。 |
| 实体音量键 | 用户现场确认可以调节。按键测试期间，Core Audio 读回多次 6.25 个百分点的变化，DisplayPort 信号幅值随音量变化。 |
| 退出 | 第一次退出转发程序后，虚拟输出已被替换，默认媒体输出回到 eqMac 的 LEN-A570-B-C。 |

探针绑定这一台显示器和一种音频格式。拔插和唤醒在下述主应用版本中继续验证。

#### 主应用集成

第一版主应用沿用虚拟回环。在「显示 → 音频输出」开启「外接显示器音量控制」后，首次使用会引导安装 `QuietFacetAudio.pkg`，并通过系统授权读取虚拟回环。关闭开关会撤下虚拟输出，并恢复可用的原输出。

| 检查 | 本机签名候选包结果 |
| --- | --- |
| 安装与开启 | 从主应用打开系统安装器，安装收据和 HAL 组件签名均已核对。主应用获得权限后自动选择 `LEN-A570-B-C (QuietFacet)`，收到非零 DisplayPort 采样。 |
| 关闭与重新开启 | 关闭后系统设备列表撤下虚拟输出，默认回到真实 `LEN-A570-B-C`。重新开启后虚拟输出重新注册并成为默认。 |
| 拔插 | 01:40:08 拔线后虚拟设备撤下，默认输出切到 MacBook Pro 扬声器。01:40:24 接回同一台显示器后，主应用用相同 UID 重建转发。播放测试音时读到 DisplayPort 峰值 0.002438，用户现场确认出声。 |
| 睡眠唤醒 | 电源日志记录 01:41:50 进入睡眠、01:42:00 从深度空闲唤醒。QuietFacet 在 01:42:01.510 恢复虚拟默认输出。第一声短音在 DisplayPort 回调中有非零采样，现场未听到。保持同一次唤醒后的路由，重新播放三声清晰短音，用户现场确认全部听到。唤醒后全程无需重新切换输出或开关。 |

本轮通过 30 项 Swift 自动化测试。真机范围为该显示器的双声道、48 kHz DisplayPort 音频。

#### 仅输出驱动模式

音频组件构建 4 沿用「显示 → 音频输出」中的开关。安装包更新 HAL 组件，并安装以系统 Core Audio 账户运行的按需 XPC 服务。该服务仅验证连接方和转交匿名共享内存句柄，PCM 由驱动直接送往主应用。

| 检查 | 本机结果 |
| --- | --- |
| 麦克风权限 | 安装包的主应用无麦克风用途声明和音频输入 entitlement。播放时 Core Audio 的 QuietFacet 进程报告 `RunningInput=0`、`RunningOutput=1`，虚拟设备报告 0 个输入声道。 |
| XPC 验证 | 两个服务均拒绝没有相应签名标识的独立命令行进程。Developer ID 构建要求主应用与驱动来自同一 Apple 签名团队，本机验证使用临时签名。 |
| 系统滑块与实体键 | 系统设置显示 QuietFacet 为所选输出，滑块从 18.75% 调至 33% 并读回。用户现场确认实体音量键可调。 |
| 拔插 | 02:04:32 拔线后虚拟输出消失，系统切回 MacBook Pro 扬声器。02:04:39 接回后恢复 QuietFacet 输出，用户确认听到短音。 |
| 睡眠唤醒 | 电源日志记录 02:05:34 进入系统睡眠、02:05:35 完全唤醒。QuietFacet 收到唤醒通知后约 1 秒恢复默认输出，用户确认听到三声短音。该轮为短时系统睡眠。 |

32 项自动化测试通过，其中两项验证共享内存映射和无效句柄拒绝。本轮只验收了上述显示器及本地安装包。

## 访达

| 项目 | 证据 |
| --- | --- |
| Finder 运行 | 系统启动内嵌扩展并记录产品初始化事件。实际菜单动作、模板和终端结果见[真机回归](#右键操作与关闭窗口回归)。 |
| 新建文件 | 并发新建同名 JSON 只有一次成功。已有文件保留，目录无临时残留。验证 Finder 空白区域、目录及单文件的目标解析。 |
| Office 模板 | 本地生成并随包分发 `.docx`、`.xlsx`、`.pptx`，其 OOXML 压缩结构校验通过。Word、Excel、PowerPoint 分别打开测试副本并产生编辑锁，三个程序均持有对应文件句柄。纯文本、富文本、JSON、Markdown、HTML 由 AppKit 应用生成。 |
| Terminal | 原生 NSWorkspace 接口将目录交给系统 Terminal，独立查询新 shell 的实际工作目录与包含中文、空格、单引号、加号和 `&` 的测试路径相符。 |

### 访达扩展命令行验证

2026-12-02 在 macOS 27.2.1（26B131）、Apple Silicon 上验证。活动工具链为 `/Library/Developer/CommandLineTools`，Apple Swift 为 6.4.2，SDK 为 27.2。SwiftPM 清单采用 Swift 6 语言模式与 macOS 27.0 部署目标。

这轮独立探针与后续产品扩展分开记录。产品包在「文稿」中的实际右键动作见[真机回归](#右键操作与关闭窗口回归)。

在已登录 Finder 的图形会话中，单独验证右键菜单：

```sh
./Scripts/check-finder-probe.sh --menu-only
```

等待脚本提示后，对 Finder 窗口内的 `QuietFacet Finder Probe.txt` 右键，选择「QuietFacet Finder 验证」。脚本核对 Finder 请求菜单和执行动作的两条日志。该模式用临时签名和 App Sandbox，验证结束或超时后禁用并移除探针注册。

#### App Groups 双向通信

使用 QuietFacet 主程序的探针模式和沙盒 Finder Sync 扩展，将双方的 App Groups entitlement 设为同一组。宿主用公开的 `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` 定位共享容器，原子写入带运行 ID 和修订 ID 的设置。扩展读取设置并写回目录观察回执。宿主重新启动后校验运行 ID、修订 ID、事件类型和回执进程。启用菜单联测时，扩展还会从共享设置读取菜单标题，点击后写回独立回执。

使用钥匙串中的 Apple 签名身份，以及该签名所属 Team ID 开头的 macOS App Group 标识：

```sh
QUIETFACET_FINDER_SIGN_IDENTITY='钥匙串中的签名身份名称或 SHA-1' \
QUIETFACET_FINDER_GROUP_ID='TEAMID.com.example.quietfacet.finderprobe' \
./Scripts/check-finder-probe.sh --menu
```

省略 `--menu` 时只验证双向通信。脚本先签沙盒扩展再签宿主，校验双方签名及 Team ID，经 Launch Services 注册并用 `pluginkit` 启用。构建及测试目录位于 `.build/FinderGroupProbe/`。 [Apple App Groups 配置](https://developer.apple.com/documentation/xcode/configuring-app-groups) · [macOS 命令行分发签名](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac)

| 验证项 | 结果 |
| --- | --- |
| SwiftPM 编译、嵌套打包、临时签名和注册 | 通过。扩展为 arm64 Mach-O，宿主和 `.appex` 通过严格签名校验。 |
| Finder 加载和目录观察 | 通过。Finder 启动扩展并触发 `beginObservingDirectory`。 |
| 真实右键菜单与点击 | 手动窗口内本次未收到菜单及点击回调，测试超时。自动化会话没有 Finder 辅助功能访问权限。 |
| App Groups 临时签名 | 写入受保护容器时失败。两端签名显示相同的 App Groups entitlement，宿主获得容器 URL，但创建测试目录返回 `NSCocoaErrorDomain 513`。`containermanagerd` 日志确认签名不具备容器访问权，并提示使用签名所属 Team ID 前缀。 |
| App Groups 授权签名联测 | 待验证。本机没有可用的 Apple 代码签名身份。 |
| 产品功能与分发 | 桌面／文稿／外置卷覆盖、文件授权、产品级一次性请求领取、Developer ID、公证和 Gatekeeper 待验证。 |

使用 Apple 授权 App Group 的验证结果作为首发证据。签名通过、可解析容器 URL 及扩展初始化分别有自己的检查，双向通信以宿主读回匹配的扩展回执为准。 [Apple App Group 容器访问](https://developer.apple.com/documentation/xcode/accessing-app-group-containers)

### Finder 真机右键验收

安装包在 Finder 共享配置的授权目录列表为空时，仍在访达的「桌面」文件夹右键菜单显示「在 Terminal 中打开」「拷贝路径」和「新建文件」。已验证三个开关默认开启、独立保存，以及根目录观察与操作授权隔离。

修复前，沙盒探针证实 Foundation 的两个主目录查询均返回与 POSIX 账户主目录不同的位置。产品扩展虽能启动，打开真实「文稿」时未收到目录观察事件。修复后使用 POSIX 用户记录确定监控根目录，同一机器上的产品扩展收到 Finder 的目录观察事件。

本轮使用临时签名的产品扩展和「文稿 → QuietFacet Finder QA → QuietFacet Finder Test.txt」。仅对这个验收文件，菜单将拷贝路径项标注为「QuietFacet · 拷贝路径」，以区分其他扩展。Finder 请求菜单与拷贝回调分别写日志。拷贝成功以系统剪贴板读回同一路径为准。实时菜单与点击证据仍在等待。

#### 本地包的终端与新建文件入口

0.1.0 本地包没有配置 App Group，扩展因读不到快照而隐藏终端和新建文件入口。0.1.1 本地包使用专用通信目录，共享菜单偏好和一次性请求。在 macOS 27.2.1 上，主应用成功发布设置，使用相同权限的沙盒探针读回设置并提交终端及新建 `.txt` 请求，独立宿主进程成功领取两项请求。系统已注册并启用 0.1.1 扩展，Finder 加载新版并在打开桌面目录后发出目录观察回调。桌面空白处实际菜单和点击仍需手动复验。

复验发现测试包和解压包使用同一扩展标识，系统日志记录同一标识对应不同路径的启动冲突。将验证通过的 0.1.1 构建固定安装到 `/Applications/QuietFacet.app`，注销各项目测试包的扩展记录后，`pluginkit` 仅列出该安装目录的启用记录。Finder 从该目录加载扩展，并在打开桌面和文稿目录时发出观察回调。

将本机偏好、通信目录、缓存和扩展容器移入备份后，从默认设置重新注册并重启 Finder。系统日志记录到一次实际打开右键菜单，扩展仍无菜单返回记录。0.1.2 补齐 Finder Sync 扩展属性字典，在菜单入口与目标校验处添加诊断，日志记录菜单种类和跳过原因。新版以干净设置启动，只有一条扩展注册记录，29 项自动化测试通过。 [Apple Finder Sync 配置指南](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html)

0.1.2 在桌面右键时仍未收到菜单回调。同一 Finder 进程中，单独注册的沙盒对照扩展对临时本地子目录中的文件收到 `contextualMenuForItems` 与有效目标 URL，Finder 显示验证项，并调用了点击动作。该对照省去了产品设置、目录切换和动作通信。NewFile 和 Shellcut 在系统中已注册但禁用。Keka 启用时对照菜单正常。临时关闭 Keka 后，Finder 结束了其扩展请求，但测试窗口内未记录到新的右键操作，桌面交叉验证尚未完成。

桌面对照沿用已验证的最小扩展二进制，将监控目录换为用户的桌面目录。对照扩展收到 5 次 `contextualMenuForContainer` 回调，均带有目标 URL，菜单动作成功触发 3 次。0.1.3 在每个扩展进程启动时主动提交监控目录，之后由配置或卷变动更新，目录观察回调只记录事件。新版安装后收到并返回了 10 次右键菜单。两轮日志均未同步记录点击落在访达窗口还是壁纸层。29 项自动化测试通过。

同步采集鼠标点击位置类型和系统日志后，确认 0.1.3 在壁纸空白处的 4 次右键均触发 Finder 菜单，扩展收到 0 次回调。访达窗口里的 3 次右键中，有 2 次收到并返回菜单。最小扩展的分位置复验窗口内未捕获到点击，复验结束后已注销临时扩展并恢复产品注册。 [Apple 关于窗口背景菜单的说明](https://developer.apple.com/documentation/findersync/fimenukind/contextualmenuforcontainer)

用户在「访达偏好设置 → 授权目录」加入根目录 `/` 后，确认壁纸空白处恢复显示两个菜单项。随后读回配置确认根目录已添加，系统日志显示监控目录从 4 个变为 5 个，并记录多次菜单请求与返回。目前「授权目录」同时用于向 Finder 注册监控范围，以及在主应用执行动作时校验目标目录。目录书签用于点击动作后的文件操作。

### 终端与访达请求

系统 Terminal 已实测打开正确的工作目录。Warp、Warp Preview、kitty、Ghostty 已接入各自的 URI 或启动参数方案。iTerm 与 Prompt 的目录 URL 交付需要应用明确声明可打开文件夹。第三方终端还需命中 `TerminalCompatibility.json` 中的已验证版本和构建号。本轮该清单为空，设置仅开放系统 Terminal。参数测试覆盖空格、中文、引号、`&` 和标签页不可用时的回退。 [Warp URI](https://docs.warp.dev/terminal/more-features/uri-scheme/) · [kitty 启动参数](https://sw.kovidgoyal.net/kitty/invocation/) · [Ghostty 配置](https://ghostty.org/docs/config/reference)

用隔离目录模拟请求时，八个并发消费者中恰好一个原子领取成功，过期和损坏请求被拒绝。主应用保存和撤销用户选取目录的安全范围书签，独立探针确认书签创建成功。外置卷启用时，扩展订阅系统挂载和卸载通知。授权签名后的实际接力、书签跨次启动和外置卷创建仍需联测。

#### 右键操作与关闭窗口回归

0.1.4 的产品扩展采用 Finder 动作回调提供的目标 URL。真机在「文稿 → QuietFacet Finder QA」点击打开 Terminal 和新建纯文本、Word，日志确认请求入队、主应用领取和执行成功。访达菜单移除设置入口，拷贝路径使用系统访达图标，新建文件入口由文字与子菜单箭头组成，文件类型仍显示各自图标。

0.1.5 从具体文件类型直接新建。用已安装的主应用处理四项文件请求，在预置 `未命名.txt` 的目录内创建 `未命名 2.txt`、`未命名 3.txt`、`未命名 4.txt` 和 `未命名.docx`。核对了已有文件内容及 Word 模板结构。30 项 Swift Testing 测试通过，覆盖并发时自动命名和同名保护。

[设置窗口关闭及后台回归](#设置窗口关闭及后台回归)另有生命周期记录。

## 截图

| 项目 | 证据 |
| --- | --- |
| 截图与编辑 | 固定像素夹具测试裁切、圆角透明度、阴影及九种标注渲染。系统独立剪贴板通过真实 PNG 写入和读取。 |
| 本机 OCR | 五组离线像素样本通过。 [样本与结果](#本机-ocr-与自动化) |

### 六种截图实际取帧

2026-12-02 在 macOS 27.2.1 的 3200 × 1800 单显示器上执行。验收 App 获得系统屏录授权后，通过生产 `CaptureCoordinator`、ScreenCaptureKit 和成片渲染器抓取独立进程绘制的红蓝测试窗口。区域和窗口点击坐标由验收器提交，测试未调用系统剪贴板或保存屏幕图像。报告只包含尺寸和通过状态。

| 模式 | 原始帧（像素） | 成片（像素） | 关键检查 |
| --- | --- | --- | --- |
| 区域截图 | 3200 × 1800 | 560 × 300 | 定位测试图并校验选区的 Retina 像素尺寸 |
| 上次区域 | 3200 × 1800 | 560 × 300 | 输出尺寸和位置均与先前的区域一致 |
| 窗口截图 | 920 × 664 | 920 × 664 | 匹配测试窗口 ID，输出完整窗口画面 |
| 全屏截图 | 3200 × 1800 | 3200 × 1800 | 输出完整主显示器画面 |
| 固定尺寸 | 3200 × 1800 | 400 × 300 | 输出符合 400 × 300 像素预设 |
| 延时全屏 | 3200 × 1800 | 3200 × 1800 | 保持全屏尺寸，实际延时 3.14 秒 |

六种成片均通过测试图颜色检查。本轮覆盖实际取帧与合成，物理键盘触发、混合缩放多屏和屏幕边缘可视验收仍单独跟踪。

使用 `./Scripts/build-capture-acceptance.sh` 构建验收 App，打开脚本输出的应用。授权后选择「开始验收」。报告位于 `.build/LiveAcceptance/capture-results.json`。

### 截图保留右键菜单

区域和固定尺寸的回归测试通过生产截图协调器打开原生选区浮层。测试画面在浮层显示后切换颜色，用于模拟菜单收起。修复前两种模式都输出切换后的像素，修复后都在浮层显示前取帧并保留原始像素。真实右键菜单展开时按物理快捷键的复验仍待完成。

### 滚动长截图

截图工具条的复制操作显示为勾号。自动化检查验证勾号与长截图图标分别调用对应动作，并核对 Return 键和辅助提示。长截图会话的轮廓允许在原应用里滚动。完成后以原始像素尺寸进入编辑器，后续可复制图像或保存 PNG。

同进程的原生滚动测试窗口用 ScreenCaptureKit 获取首帧和三次滚动后的画面，再交给产品拼接器。图像由 640 × 440 像素拼接为 640 × 824 像素，宽度保持一致，新增高度与三个滚动位移相符。独立像素测试覆盖行顺序、重复帧、倒滚、无重叠时保留原进度，以及从重叠处继续拼接。外部应用的整条交互路径和峰值内存仍待真机复验。 [Apple 单帧截图 API](https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager/captureimage%28contentfilter%3Aconfiguration%3Acompletionhandler%3A%29)

### 本机 OCR 与自动化

使用 `sandbox-exec` 禁止测试进程访问网络，并用生产 Apple Vision 适配器识别五组合成图像。英文、简体中文、中英混排、全空白和完全遮盖均通过。系统报告 32 种识别语言，包含 `en-Latn-US` 和 `zh-Hans-CN`。识别结果版本测试验证编辑或重开会话后拒绝旧结果。撤销测试覆盖按逆序恢复标注、选区和样式，并确认复用原始帧。样本结果位于 `.build/OfflineOCR/results.json`。

### 跨应用全局快捷键

`./Scripts/build-capture-acceptance.sh --global-hotkey` 用生产应用的菜单动作、Carbon 快捷键注册器和截图管线构建独立验收包。打开脚本输出的应用，授权屏幕录制并选择「开始验收」。应用隐藏菜单栏和工具栏入口，另起一个红蓝测试进程。测试窗口在前台时按 Control + Shift + W。验收核对快捷键回调时的前台进程、菜单显隐、实际捕获的窗口 ID、像素尺寸和测试图颜色。只把结果写到 `.build/CrossAppAcceptance/cross-app-results.json`。

本次验收包通过签名检查，窗口截图快捷键 Control + Shift + W 注册成功。当轮运行报告为 `permission_required`，尚未取得跨应用实体按键与真实取帧的结果。

## 界面回归

### 首轮本地候选包功能验证

| 项目 | 证据 |
| --- | --- |
| 设置和快捷键 | Swift Testing 验证六个默认键位、偏好持久化及菜单显隐模型。真实 Carbon 注册验证冲突时保留旧键并能释放绑定。 |
| 自动化 | 22 项 Swift Testing 测试、7 项 AppKit 生命周期检查和 5 组离线 OCR 样本通过。 |

### 设置窗口关闭及后台回归

Release AppKit 验收通过 17 项检查。原生关闭按钮关闭设置窗口并切换为后台运行，既有菜单栏状态项保持可用，从该菜单可重新打开设置。设置窗口右上角快捷菜单按钮已移除。

### 设置窗口与内存

在同一台本机以 Release 构建测量从「截图」切到「访达」并完成布局和绘制。首次从 98.0 ms 变为 96.5 ms，随后 15 次切换的中位数从 48.2 ms 降至 14.7 ms。访达页首次进入时创建，窗口内按当前配置复用，随设置窗口释放。生命周期验收检查切出后隐藏页面以及切回后复用同一视图。

Release AppKit 生命周期验收通过七项检查，涵盖后台启动、打开设置、菜单兜底项、关闭菜单栏入口、三种外观、关闭回后台和重开委托回调。访达设置使用 AppKit 可复用表格单元和按文件格式分组的 SF Symbols，访达扩展的右键菜单使用系统文件图标。试用系统文件图标时，访达设置页的主进程曾达到 76.34 MiB。下表按主应用 physical footprint 计量，数据来源为 `.build/LifecycleAcceptance/results.json`。

| 阶段 | 主应用内存 |
| --- | ---: |
| 打开设置前 | 15.66 MiB |
| 首次打开设置 | 30.41 MiB |
| 访达设置页 | 43.25 MiB |
| 浏览四页并关闭三秒后 | 39.11 MiB |
| 通过 AppKit 委托重开 | 40.39 MiB |

### 原型界面回归

截图设置使用两列快捷键表，支持行内录入、取消和清除。通用设置展示外观、输出、快捷项和后台关闭入口。访达支持菜单预览、文件模板、终端及访达偏好。显示页分组展示驱动开关与设备状态。截图编辑保留标注和输出分组及独立选区样式面板。

上轮顶部页签版通过 22 项 Swift Testing 测试和 10 项 AppKit 生命周期检查，浏览设置时最高采样为 101.64 MiB，关闭并回到后台三秒后为 48.95 MiB。当前原生侧栏版本见下节。

### macOS 原生样式

设置使用 NSSplitViewController 侧栏、统一窗口标题与原生工具栏菜单。各页使用浅色和深色自适应的分组表单。访达菜单预览为设置行，模板、终端设置与访达偏好各有入口。截图浮层将 SF Symbols 标注按钮与输出分组置于同一块 Liquid Glass 上，选区检查器使用系统滑块、开关和颜色选择器。 [Apple 的 macOS 27 AppKit 更新](https://developer.apple.com/videos/play/wwdc2026/289/) · [Apple 的 AppKit 侧栏和工具栏说明](https://developer.apple.com/videos/play/wwdc2025/310/)

`./Scripts/check-lifecycle.sh --visual` 将样张写到 `.build/LifecycleAcceptance/previews/`。覆盖四页简中浅色、访达深色、最小窗口宽度的英文访达、两个设置表单，以及合成测试图的编辑浮层。设置样张仅取验收进程自身的窗口。另检查侧栏选中状态与标题更新、工具栏的快捷菜单和图标显隐、快捷键录入与取消，以及实验性显示开关的默认菜单项。

本轮 22 项 Swift Testing 测试与 11 项 AppKit 检查通过。打开设置前主进程为 15.75 MiB，首次打开为 34.70 MiB，浏览时最高采样 100.63 MiB，关闭三秒后为 49.52 MiB。访达扩展和主进程的合计待机占用还需复测。重新打包解包后，主程序和内嵌扩展通过严格签名校验，应用磁盘占用为 2144 KiB。

### 液态玻璃与图标

侧栏导航在渐变背景上使用 AppKit 的 `NSGlassEffectView`。顶部快捷菜单采用 `NSToolbarItem` 的高亮样式，窗口标题保留原生工具栏。两处使用系统强调色，已核对浅色、深色和中英文切换。快捷菜单在默认配置和全部快捷项隐藏时，首项均为「偏好设置…」。 [AppKit Liquid Glass](https://developer.apple.com/documentation/appkit/nsglasseffectview) · [macOS 27 工具栏与侧栏](https://developer.apple.com/videos/play/wwdc2026/289/)

[QuietFacet 高清图标](../../Resources/QuietFacetIcon.png) 使用透明背景的 1024 × 1024 PNG。命令行构建通过 `iconutil` 生成含常规和 Retina 尺寸的 `QuietFacet.icns`，并通过 `CFBundleIconFile` 供访达和 Dock 读取。

候选包解包后通过主应用与内嵌扩展签名校验。包内图标可解出 10 个尺寸，包含带透明通道的 1024 × 1024 图像。应用占用 3524 KiB。24 项 Swift Testing 测试和 14 项生命周期检查通过，注册和移除登录项的独立运行另通过登录项检查。打开设置前主进程为 9.16 MiB，关闭设置三秒后为 50.31 MiB，含扩展的待机预算待复测。

图标由内建 ImageGen 工具生成，最终提示词如下。

> One original, understated, design-studio-quality macOS application icon for QuietFacet, a screenshot utility. The design should feel contemporary, quiet and deliberate, with a restrained editorial graphic identity. Deliver a front-on square master with a genuinely transparent exterior. Center one exact continuous-corner macOS-style squircle tile occupying about 82% width, in matte charcoal blue-green (#172c32), with extremely subtle desaturated petrol (#30525c) illumination near the upper edge. The ONE graphic mark centered inside is an abstract crop symbol made of two opposing offset right-angle strokes with generously rounded ends. They have consistent bold thickness, a precisely balanced interlocking negative space, and are big enough to read at 16px. The upper-left stroke is frosted warm off-white; the lower-right stroke is muted pale glacier teal, with only a slight tonal shift across each stroke. Keep the silhouette simple and design geometric, with generous breathing room. Use a very faint tonal edge on the tile, if any. Flat frontal view, no perspective, no studio setup. No gemstones, jewels, literal diamonds, metallic rim, neon, heavy shadows, glare sparkle, texture noise, text, initials, borders, or extra decorative shapes. Single icon only, no preview grid.

### 隐藏菜单栏图标

在「退出 QuietFacet」上方选择「隐藏菜单栏图标」。验收调用菜单项的原生动作，确认菜单栏与窗口工具栏入口移除、窗口保持打开、偏好写入且通用设置同步。开启「通用 → 快捷菜单 → 显示菜单栏图标」后，两处入口恢复。隐藏图标和保存偏好独立于截图快捷键的注册。

### 登录时启动与截图提示

「通用 → 启动与后台」通过 `SMAppService.mainApp` 注册和移除登录项，使用系统状态更新开关。独立签名的验收包在同一 macOS 会话中完成注册、读回和移除。已用带登录事件标记的输入核对后台启动分支，真实注销和重新登录的启动流程仍待实测。 [Apple 登录项注册](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29) · [Apple 登录启动事件](https://developer.apple.com/documentation/coreservices/1556410-launch_apple_event_constants/keyaelaunchedasloginitem)

「通用 → 截图行为」的颜色选择器保存或重置框选浮层左下角提示的文字颜色。补充测试覆盖旧偏好读取、自定义颜色往返与提示背景对比度。
