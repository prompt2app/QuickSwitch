<p align="center">
  <img src="icon/icon_1024.png" width="128" alt="QuickSwitch 图标">
</p>

<h1 align="center">QuickSwitch 开关栏</h1>

<p align="center">
  轻量、开源的 macOS 菜单栏开关工具 —— 点一下，切换常用系统设置。<br>
  <sub>A tiny, open-source menu bar toggle app for macOS.</sub>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-blue" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Swift-单文件-orange" alt="Swift">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT">
</p>

<p align="center">
  <img src="docs/screenshot.png" width="300" alt="QuickSwitch 菜单截图">
</p>

---

> ✨ 本项目通过 **[Prompt2App](https://prompt2app.dev)** 在线生成：一句话描述想要的软件，AI 自动写出完整工程并打包。想要类似的软件？[一句话生成一个 →](https://prompt2app.dev/create)
> <br/>
> Generated online with **[Prompt2App](https://prompt2app.dev)** — describe the app you want in one sentence and AI builds it.

<!-- guide:start -->
## 使用说明

### 常用开关，点一下就切
**静音、蓝牙、深色模式，都在菜单栏。** `静音` `蓝牙` `深色模式`

![常用开关，点一下就切](docs/screenshot.png)

点菜单栏上的开关图标，弹出的菜单里是常用的系统开关，点一下就切换。已经打开的开关前面会打勾。

1. 下载 zip 并解压，把 QuickSwitch 拖进「应用程序」
2. 第一次打开如被系统拦截，到「系统设置 → 隐私与安全性」点「仍要打开」
3. 点菜单栏上的图标，选择要切换的开关

## 更多实用功能

| 功能 | 怎么用 | 快捷键 |
|---|---|---|
| 状态实时准确 | 每次打开菜单都会重新读取系统状态，所以就算你在系统设置里改过，菜单上的勾也不会错。 | `菜单栏图标` |
| 屏幕清洁，擦屏不误触 | 点「屏幕清洁」后，键盘和鼠标操作会被暂时锁住，可以放心擦屏幕和键盘。按住 Esc 2 秒就能退出，2 分钟后也会自动退出。 | `屏幕清洁` `Esc` |
| 开机启动，省心 | 勾选「开机启动」后，每次开机都会自动出现在菜单栏里，不用再手动打开。 | `开机启动` |
| 防止休眠 | 勾选后电脑不会自动休眠。退出 QuickSwitch 时会自动恢复原来的休眠设置。 | `防止休眠` |
| 夜览和台前调度 | 夜览可以一键开关护眼的暖色显示，台前调度可以一键开关多窗口的台前排列。 | `夜览` `台前调度` |
| 隐藏桌面文件 | 一点就让桌面上的文件图标消失，需要时再点一下恢复。显示隐藏文件则可以让访达里显示平时看不到的文件。 | `隐藏桌面文件` `显示隐藏文件` |
| 自动隐藏程序坞 | 勾选后，程序坞平时隐藏，把鼠标移到屏幕底部才出现。 | `自动隐藏程序坞` |
| 推出外接磁盘 | 有外接硬盘或 U 盘时，菜单里会出现「推出外接磁盘」，点一下就能安全推出，不用去访达里找。 | `推出外接磁盘` |
| 检查更新和反馈问题 | 菜单里可以手动检查更新，也可以点「反馈问题…」写下问题或建议，还能附上截图。 | `检查更新…` `反馈问题…` |

<!-- guide:end -->

## ✨ 特点

- **一个菜单搞定**：常用系统开关集中在菜单栏，不用翻系统设置
- **状态实时准确**：每次打开菜单都直接读取系统当前状态，在别处改过也不会错
- **打开不卡顿**：状态读取走 CFPreferences / CoreAudio 原生接口，不启动额外进程
- **纯净无依赖**：单个 Swift 文件，无第三方库，无数据收集；只在检查更新时联网，点「反馈问题」时才会把你填写的内容发送到 prompt2app.cn
- **中文界面**，不占程序坞

## 🎛 功能

### 开关

| 开关 | 说明 |
|---|---|
| 🔇 静音 | 静音 / 恢复系统声音 |
| 📶 蓝牙 | 打开 / 关闭蓝牙。注意：关闭后蓝牙键盘、鼠标会断开 |
| 🗂 隐藏桌面文件 | 桌面上的文件全部隐藏，文件不会被删除，访达「桌面」文件夹里照常可见 |
| 🌅 夜览 | 屏幕色温变暖，晚上更护眼 |
| 🪟 台前调度 | 开启后屏幕左侧显示最近使用的应用 |
| 🌙 深色模式 | 切换深色 / 浅色外观 |
| ☕️ 防止休眠 | 保持屏幕常亮，合上盖子也不休眠（开关时需输入管理员密码）；退出 QuickSwitch 后自动恢复 |
| ⬇️ 自动隐藏程序坞 | 程序坞自动隐藏，腾出屏幕空间 |
| 👁 显示隐藏文件 | 访达中显示 `.` 开头的隐藏文件 |

### 操作

| 操作 | 说明 |
|---|---|
| 🧽 屏幕清洁 | 所有屏幕全黑，屏蔽键盘和鼠标，放心擦屏幕和键盘（含媒体键、触控板）。**按住 Esc 2 秒退出**，或 2 分钟后自动退出。需在「系统设置 → 隐私与安全性 → 辅助功能」中允许 QuickSwitch，否则只能部分屏蔽 |
| ⏏️ 推出外接磁盘 | 一键推出 U 盘、移动硬盘、SD 卡和磁盘映像。插着外接磁盘时才显示 |
| 📺 退出投屏 | 取消显示器镜像。镜像（投屏）时才显示 |

另有「开机启动」「检查更新…」选项。有新版本时菜单栏图标右上角出现小圆点，菜单顶部显示「新版本 X 可用…」，可选择下载、跳过此版本或稍后提醒。

检查更新：启动 15 秒后和之后每 12 小时，向 `https://prompt2app.dev/apps/quickswitch/latest.json` 发一个普通 GET 请求，不带任何设备标识或参数。

## 📦 安装

需要 **macOS 13 及以上**，以及 Xcode 命令行工具：

```bash
xcode-select --install
```

然后克隆并编译：

```bash
git clone https://github.com/prompt2app/QuickSwitch.git
cd QuickSwitch
./build.sh
```

`build.sh` 会编译、ad-hoc 签名，安装到 `/Applications/QuickSwitch.app` 并启动。之后菜单栏会出现一个方框闪电图标。

**更新**：`git pull && ./build.sh`

**卸载**：退出 QuickSwitch，删除 `/Applications/QuickSwitch.app` 即可。

## 🔐 权限说明

| 时机 | 弹窗 | 原因 |
|---|---|---|
| 首次切换「深色模式」 | 允许控制「系统事件」 | macOS 只能通过系统事件切换外观，点「允许」即可 |

其他功能不需要额外授权。

## ⚠️ 已知限制

- **夜览**调用了系统私有框架 CoreBrightness，未来 macOS 版本可能失效
- **退出投屏**只是取消镜像，AirPlay 连接本身不会断开，电视会变成一块扩展屏；彻底断开需在「系统设置 → 显示器」中操作
- **屏幕清洁**无法屏蔽电源键、触控 ID；亮度、音量等媒体键需授予辅助功能权限后才能屏蔽
- 切换「隐藏桌面文件」「显示隐藏文件」会重启访达，切换「自动隐藏程序坞」会重启程序坞，界面闪一下属正常现象
- 由于是 ad-hoc 签名，重新编译后需要重新勾选「开机启动」

## 🛠 开发

```
QuickSwitch/
├── main.swift          # 全部代码
├── Info.plist          # 应用配置
├── build.sh            # 编译 + 安装 + 启动
├── tests/              # 检查更新的测试：./tests/run.sh
├── docs/
│   └── screenshot.png  # README 截图
└── icon/
    ├── make_icon.swift # 用代码绘制应用图标
    ├── icon_1024.png
    └── AppIcon.icns
```

### 添加新开关

在 `main.swift` 的 `switches` 数组里加一项：

```swift
Switch(title: "名称", symbol: "SF Symbol 名称",
       isOn: { /* 返回当前是否开启 */ },
       set: { on in /* 执行开启或关闭 */ })
```

`symbol` 可在 Apple 的 [SF Symbols](https://developer.apple.com/sf-symbols/) 应用里查找。

### 重新生成图标

```bash
cd icon
swift make_icon.swift icon_1024.png
mkdir AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s icon_1024.png --out AppIcon.iconset/icon_${s}x${s}.png
  sips -z $((s*2)) $((s*2)) icon_1024.png --out AppIcon.iconset/icon_${s}x${s}@2x.png
done
iconutil -c icns AppIcon.iconset -o AppIcon.icns && rm -rf AppIcon.iconset
```

## 🤝 参与贡献

欢迎提 Issue 和 Pull Request：新开关的点子、Bug 反馈、新系统的适配都可以。

## 📄 许可证

[MIT](LICENSE)
