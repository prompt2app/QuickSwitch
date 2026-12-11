// 开关栏（QuickSwitch）—— 菜单栏一键开关工具
// 编译：./build.sh

import AppKit
import ServiceManagement
import CoreAudio

// MARK: - Shell 工具

@discardableResult
func sh(_ cmd: String) -> String {
    let p = Process()
    let out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/zsh")
    p.arguments = ["-c", cmd]
    p.standardOutput = out
    p.standardError = Pipe()
    do { try p.run() } catch { return "" }
    p.waitUntilExit()
    let data = out.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
}

func osa(_ script: String) -> String {
    sh("osascript -e '\(script)'")
}

/// 读取偏好设置布尔值（直接调用 CFPreferences，不启动进程，几乎零耗时）
func readBool(_ domain: String, _ key: String, fallback: Bool) -> Bool {
    let d = domain as CFString
    CFPreferencesAppSynchronize(d)   // 读取其他进程刚写入的最新值
    guard let v = CFPreferencesCopyAppValue(key as CFString, d) else { return fallback }
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    if let str = v as? String { return ["1", "true", "yes"].contains(str.lowercased()) }
    return fallback
}

/// 当前是否深色模式（读全局偏好 AppleInterfaceStyle）
func isDarkMode() -> Bool {
    CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
    let v = CFPreferencesCopyAppValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication)
    return (v as? String) == "Dark"
}

/// 默认输出设备是否静音（CoreAudio，不走 AppleScript）
func isOutputMuted() -> Bool {
    var device = AudioObjectID(0)
    var size = UInt32(MemoryLayout<AudioObjectID>.size)
    var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                          mScope: kAudioObjectPropertyScopeGlobal,
                                          mElement: kAudioObjectPropertyElementMain)
    guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr
    else { return false }
    var muted = UInt32(0)
    size = UInt32(MemoryLayout<UInt32>.size)
    addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                      mScope: kAudioDevicePropertyScopeOutput,
                                      mElement: kAudioObjectPropertyElementMain)
    guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &muted) == noErr else { return false }
    return muted != 0
}

// MARK: - 夜览（调用系统私有框架 CoreBrightness）

enum NightShift {
    nonisolated(unsafe) private static let client: NSObject? = {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        guard let cls = NSClassFromString("CBBlueLightClient") as? NSObject.Type else { return nil }
        return cls.init()
    }()

    static var available: Bool { client != nil }

    static func isOn() -> Bool {
        let sel = NSSelectorFromString("getBlueLightStatus:")
        guard let c = client, c.responds(to: sel) else { return false }
        typealias F = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
        let f = unsafeBitCast(c.method(for: sel), to: F.self)
        // 状态结构体：{ BOOL active; BOOL enabled; ... }，enabled 在偏移 1
        let buf = UnsafeMutableRawPointer.allocate(byteCount: 128, alignment: 8)
        defer { buf.deallocate() }
        buf.initializeMemory(as: UInt8.self, repeating: 0, count: 128)
        guard f(c, sel, buf) else { return false }
        return buf.load(fromByteOffset: 1, as: UInt8.self) != 0
    }

    static func set(_ on: Bool) {
        let sel = NSSelectorFromString("setEnabled:")
        guard let c = client, c.responds(to: sel) else { return }
        typealias F = @convention(c) (AnyObject, Selector, Bool) -> Bool
        let f = unsafeBitCast(c.method(for: sel), to: F.self)
        _ = f(c, sel, on)
    }
}

// MARK: - 蓝牙（IOBluetooth 框架导出的 C 函数，blueutil 同款，不启动进程）

enum Bluetooth {
    private typealias GetFn = @convention(c) () -> Int32
    private typealias SetFn = @convention(c) (Int32) -> Void

    nonisolated(unsafe) private static let handle: UnsafeMutableRawPointer? =
        dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_NOW)

    private static let getPower: GetFn? = {
        guard let h = handle, let p = dlsym(h, "IOBluetoothPreferenceGetControllerPowerState") else { return nil }
        return unsafeBitCast(p, to: GetFn.self)
    }()

    private static let setPower: SetFn? = {
        guard let h = handle, let p = dlsym(h, "IOBluetoothPreferenceSetControllerPowerState") else { return nil }
        return unsafeBitCast(p, to: SetFn.self)
    }()

    static var available: Bool { getPower != nil && setPower != nil }

    static func isOn() -> Bool { (getPower?() ?? 0) != 0 }

    static func set(_ on: Bool) { setPower?(on ? 1 : 0) }
}

// MARK: - 镜像显示（系统公开接口 CoreGraphics）

enum Mirroring {
    static func onlineDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &ids, &count)
        return Array(ids.prefix(Int(count)))
    }

    /// 是否有显示器处于镜像状态（包括 AirPlay 投屏）
    static func isActive() -> Bool {
        onlineDisplays().contains { CGDisplayIsInMirrorSet($0) != 0 }
    }

    /// 取消所有镜像，成功返回 true
    static func stop() -> Bool {
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let config else { return false }
        for d in onlineDisplays() where CGDisplayMirrorsDisplay(d) != kCGNullDirectDisplay {
            CGConfigureDisplayMirrorOfDisplay(config, d, kCGNullDirectDisplay)
        }
        return CGCompleteDisplayConfiguration(config, .forSession) == .success
    }
}

// MARK: - 推出外接磁盘

enum ExternalDisks {
    /// 可推出的本地磁盘：U 盘、移动硬盘、SD 卡、挂载的磁盘映像（不含网络共享和系统盘）
    static func list() -> [URL] {
        let keys: [URLResourceKey] = [.volumeIsEjectableKey, .volumeIsRemovableKey,
                                      .volumeIsInternalKey, .volumeIsLocalKey, .volumeIsRootFileSystemKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys,
                                                         options: [.skipHiddenVolumes]) ?? []
        return urls.filter { url in
            guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return false }
            if v.volumeIsRootFileSystem == true || v.volumeIsLocal == false { return false }
            return v.volumeIsEjectable == true || v.volumeIsRemovable == true || v.volumeIsInternal == false
        }
    }

    /// 推出全部，返回推出失败的磁盘名和原因
    static func ejectAll() -> [String] {
        var failed: [String] = []
        for url in list() {
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: url)
            } catch {
                failed.append("\(url.lastPathComponent)：\(error.localizedDescription)")
            }
        }
        return failed
    }
}

// MARK: - 检查更新（纯函数，测试见 tests/run.sh）
// UPDATE-PURE-BEGIN

/// prompt2app.dev 上的最新版本信息（latest.json）
struct LatestRelease: Decodable {
    let version: String
    let notes: [String: [String]]?
    let page: [String: String]?
    let downloads: [String: String]?
}

/// "1.10.0" → [1, 10, 0]；开头的 v 和 -beta 之类的后缀忽略
func versionParts(_ v: String) -> [Int] {
    var s = v.trimmingCharacters(in: .whitespaces)
    if s.first == "v" || s.first == "V" { s.removeFirst() }
    return s.split(separator: ".").map { Int($0.prefix { ("0"..."9").contains($0) }) ?? 0 }
}

/// a 比 b 新返回 true：逐段按数字比较，1.10.0 > 1.9.0，1.2 和 1.2.0 相同
func isNewerVersion(_ a: String, than b: String) -> Bool {
    let x = versionParts(a), y = versionParts(b)
    for i in 0..<max(x.count, y.count) {
        let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
        if p != q { return p > q }
    }
    return false
}

/// 解析 latest.json；格式不对或版本号无效返回 nil
func parseLatestRelease(_ data: Data) -> LatestRelease? {
    guard let r = try? JSONDecoder().decode(LatestRelease.self, from: data),
          r.version.first?.isNumber == true || r.version.first == "v",
          versionParts(r.version).contains(where: { $0 > 0 }) else { return nil }
    return r
}

/// 系统首选语言是中文 / 英文 / 日文就用它，其他语言用中文
func updateLanguage(_ preferred: [String]) -> String {
    let first = preferred.first?.lowercased() ?? ""
    return ["zh", "en", "ja"].first { first.hasPrefix($0) } ?? "zh"
}

/// 最多 3 条更新说明，当前语言没有就用中文
func releaseNotes(_ r: LatestRelease, lang: String) -> [String] {
    let notes = r.notes?[lang].flatMap { $0.isEmpty ? nil : $0 } ?? r.notes?["zh"] ?? []
    return Array(notes.prefix(3))
}

/// 下载地址：优先本机架构的安装包，没有就打开介绍页；只接受 http(s)
func releaseURL(_ r: LatestRelease, lang: String, arm64: Bool, slug: String) -> URL {
    let candidates = [r.downloads?[arm64 ? "mac-arm64" : "mac-x64"], r.page?[lang], r.page?["zh"]]
    for case let s? in candidates {
        if let u = URL(string: s), ["https", "http"].contains(u.scheme?.lowercased() ?? "") { return u }
    }
    return URL(string: "https://prompt2app.dev/apps/\(slug)/")!
}

// UPDATE-PURE-END

/// 新增的更新提示按系统语言显示中 / 英 / 日
let uiLang = updateLanguage(Locale.preferredLanguages)
func tr(_ zh: String, _ en: String, _ ja: String) -> String {
    uiLang == "en" ? en : uiLang == "ja" ? ja : zh
}

/// 启动 15 秒后、之后每 12 小时检查一次新版本。只发一个普通 GET，不带任何标识。
/// 测试时可改地址：环境变量 P2A_UPDATE_URL，或 defaults write com.prompt2app.QuickSwitch UpdateURL <地址>
@MainActor
final class Updater {
    static let slug = "quickswitch"
    private let skipKey = "SkippedUpdateVersion"
    private var timers: [Timer] = []
    private(set) var available: LatestRelease?
    var onChange: (() -> Void)?
    let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"

    private var feedURL: URL? {
        URL(string: ProcessInfo.processInfo.environment["P2A_UPDATE_URL"]
            ?? UserDefaults.standard.string(forKey: "UpdateURL")
            ?? "https://prompt2app.dev/apps/\(Self.slug)/latest.json")
    }

    func start() {
        for (delay, repeats) in [(15.0, false), (12 * 3600.0, true)] {
            timers.append(Timer.scheduledTimer(withTimeInterval: delay, repeats: repeats) { [weak self] _ in
                MainActor.assumeIsolated { self?.check(manual: false) }
            })
        }
    }

    func check(manual: Bool) {
        guard let url = feedURL else { return }
        Task {
            let r = await Self.fetch(url)
            self.handle(r, manual: manual)
        }
    }

    private nonisolated static func fetch(_ url: URL) async -> LatestRelease? {
        let req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        guard let (data, resp) = try? await URLSession(configuration: .ephemeral).data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return parseLatestRelease(data)
    }

    private func handle(_ r: LatestRelease?, manual: Bool) {
        guard let r else {   // 404、断网等：自动检查时什么也不提示
            if manual {
                message(tr("检查更新失败", "Couldn't check for updates", "アップデートを確認できませんでした"),
                        tr("暂时无法获取最新版本信息，请稍后再试。", "Please try again later.", "しばらくしてからもう一度お試しください。"))
            }
            return
        }
        guard isNewerVersion(r.version, than: current) else {
            available = nil
            onChange?()
            if manual { message(tr("已是最新版本", "You're up to date", "最新バージョンです"), tr("QuickSwitch 开关栏 \(current)", "QuickSwitch \(current)", "QuickSwitch \(current)")) }
            return
        }
        available = UserDefaults.standard.string(forKey: skipKey) == r.version && !manual ? nil : r
        onChange?()
        if manual { showAlert(r) }
    }

    func showAlert(_ r: LatestRelease) {
        let alert = NSAlert()
        alert.messageText = tr("新版本 \(r.version) 可用", "QuickSwitch \(r.version) is available",
                               "新しいバージョン \(r.version) があります")
        let notes = releaseNotes(r, lang: uiLang).map { "• " + $0 }.joined(separator: "\n")
        alert.informativeText = tr("当前版本 \(current)", "You have \(current).", "現在のバージョン \(current)")
            + (notes.isEmpty ? "" : "\n\n" + notes)
        alert.addButton(withTitle: tr("下载更新", "Download", "ダウンロード"))
        alert.addButton(withTitle: tr("跳过此版本", "Skip This Version", "このバージョンをスキップ"))
        alert.addButton(withTitle: tr("稍后", "Later", "後で"))
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            #if arch(arm64)
            let arm64 = true
            #else
            let arm64 = false
            #endif
            NSWorkspace.shared.open(releaseURL(r, lang: uiLang, arm64: arm64, slug: Self.slug))
        case .alertSecondButtonReturn:
            UserDefaults.standard.set(r.version, forKey: skipKey)
            available = nil
            onChange?()
        default:
            break
        }
    }

    private func message(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

// MARK: - 开关定义

struct Switch {
    let title: String
    let symbol: String
    let isOn: () -> Bool
    let set: (Bool) -> Void
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var caffeinate: Process?
    private var switches: [Switch] = []
    private let updater = Updater()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        updateIcon()
        updater.onChange = { [weak self] in self?.updateIcon() }
        updater.start()

        switches = [
            Switch(title: "静音", symbol: "speaker.slash",
                   isOn: { isOutputMuted() },
                   set: { on in _ = osa("set volume output muted \(on)") }),
            Switch(title: "蓝牙", symbol: "dot.radiowaves.left.and.right",
                   isOn: { Bluetooth.isOn() },
                   set: { on in Bluetooth.set(on) }),
            Switch(title: "隐藏桌面文件", symbol: "eye.slash",
                   isOn: { !readBool("com.apple.finder", "CreateDesktop", fallback: true) },
                   set: { on in
                       sh("defaults write com.apple.finder CreateDesktop -bool \(!on); killall Finder")
                   }),
            Switch(title: "夜览", symbol: "sun.horizon",
                   isOn: { NightShift.isOn() },
                   set: { on in NightShift.set(on) }),
            Switch(title: "台前调度", symbol: "rectangle.leadinghalf.inset.filled",
                   isOn: { readBool("com.apple.WindowManager", "GloballyEnabled", fallback: false) },
                   set: { on in
                       // 写入设置后重启 WindowManager 让它立即生效
                       sh("defaults write com.apple.WindowManager GloballyEnabled -bool \(on); killall WindowManager")
                   }),
            Switch(title: "深色模式", symbol: "moon",
                   isOn: { isDarkMode() },
                   set: { on in
                       _ = osa("tell application \"System Events\" to tell appearance preferences to set dark mode to \(on)")
                   }),
            Switch(title: "防止休眠", symbol: "cup.and.saucer",
                   isOn: { Lid.sleepDisabled() },
                   set: { [weak self] on in self?.setCaffeinate(on) }),
            Switch(title: "自动隐藏程序坞", symbol: "dock.rectangle",
                   isOn: { readBool("com.apple.dock", "autohide", fallback: false) },
                   set: { on in
                       sh("defaults write com.apple.dock autohide -bool \(on); killall Dock")
                   }),
            Switch(title: "显示隐藏文件", symbol: "doc.badge.ellipsis",
                   isOn: { readBool("com.apple.finder", "AppleShowAllFiles", fallback: false) },
                   set: { on in
                       sh("defaults write com.apple.finder AppleShowAllFiles -bool \(on); killall Finder")
                   }),
        ]

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        rebuildMenu()
    }

    /// 菜单栏图标；有新版本时右上角加一个小圆点
    private func updateIcon() {
        // 默认尺寸偏小，放大到 17pt、加粗一点，和系统菜单栏图标视觉大小一致
        let iconConfig = NSImage.SymbolConfiguration(pointSize: 17, weight: .medium)
        guard let base = NSImage(systemSymbolName: "bolt.square", accessibilityDescription: "QuickSwitch")?
            .withSymbolConfiguration(iconConfig) else { return }
        let icon = updater.available == nil ? base : NSImage(size: base.size, flipped: false) { rect in
            base.draw(in: rect)
            let dot = NSRect(x: rect.maxX - 7, y: rect.maxY - 7, width: 7, height: 7)
            NSGraphicsContext.current?.compositingOperation = .clear   // 先挖空一圈，圆点更清楚
            NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSColor.black.setFill()
            NSBezierPath(ovalIn: dot).fill()
            return true
        }
        icon.isTemplate = true   // 跟随菜单栏深浅色自动变色
        statusItem.button?.image = icon
    }

    func applicationWillTerminate(_ notification: Notification) {
        caffeinate?.terminate()
        // 退出时恢复合盖休眠，避免电脑装进包里还一直醒着发热
        if Lid.sleepDisabled() { _ = Lid.setSleepDisabled(false) }
    }

    // 每次打开菜单时重新读取状态，保证勾选和系统实际一致
    func menuWillOpen(_ menu: NSMenu) {
        rebuildMenu()
    }

    private func rebuildMenu() {
        guard let menu = statusItem.menu else { return }
        menu.removeAllItems()

        if let r = updater.available {
            let up = NSMenuItem(title: tr("新版本 \(r.version) 可用…", "QuickSwitch \(r.version) Available…",
                                          "新しいバージョン \(r.version) があります…"),
                                action: #selector(showUpdate), keyEquivalent: "")
            up.target = self
            up.image = NSImage(systemSymbolName: "arrow.down.circle", accessibilityDescription: nil)
            menu.addItem(up)
            menu.addItem(.separator())
        }

        for (i, s) in switches.enumerated() {
            let item = NSMenuItem(title: s.title, action: #selector(toggle(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = s.isOn() ? .on : .off
            item.image = NSImage(systemSymbolName: s.symbol, accessibilityDescription: nil)
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let clean = NSMenuItem(title: "屏幕清洁", action: #selector(startCleaning), keyEquivalent: "")
        clean.target = self
        clean.image = NSImage(systemSymbolName: "sparkles.rectangle.stack", accessibilityDescription: nil)
        menu.addItem(clean)

        let disks = ExternalDisks.list()
        // 没有外接磁盘时不显示，菜单更干净
        let eject = NSMenuItem(title: "推出外接磁盘", action: #selector(ejectDisks), keyEquivalent: "")
        eject.target = self
        eject.isHidden = disks.isEmpty
        eject.toolTip = disks.map(\.lastPathComponent).joined(separator: "、")
        eject.image = NSImage(systemSymbolName: "eject", accessibilityDescription: nil)
        menu.addItem(eject)

        let mirrored = Mirroring.isActive()
        // 只在镜像（投屏）时显示
        let cast = NSMenuItem(title: "退出投屏", action: #selector(stopMirroring), keyEquivalent: "")
        cast.target = self
        cast.isHidden = !mirrored
        cast.image = NSImage(systemSymbolName: "rectangle.on.rectangle.slash", accessibilityDescription: nil)
        menu.addItem(cast)

        menu.addItem(.separator())

        let login = NSMenuItem(title: "开机启动", action: #selector(toggleLogin(_:)), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        let check = NSMenuItem(title: tr("检查更新…", "Check for Updates…", "アップデートを確認…"),
                               action: #selector(checkForUpdates), keyEquivalent: "")
        check.target = self
        menu.addItem(check)

        let feedback = NSMenuItem(title: tr("反馈问题…", "Send Feedback…", "フィードバックを送る…"),
                                  action: #selector(sendFeedback), keyEquivalent: "")
        feedback.target = self
        menu.addItem(feedback)

        let quit = NSMenuItem(title: tr("退出 QuickSwitch 开关栏", "Quit QuickSwitch", "QuickSwitch を終了"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    @objc private func toggle(_ sender: NSMenuItem) {
        let s = switches[sender.tag]
        s.set(sender.state != .on)
    }

    @objc private func showUpdate() {
        if let r = updater.available { updater.showAlert(r) }
    }

    @objc private func checkForUpdates() {
        updater.check(manual: true)
    }

    @objc private func sendFeedback() {
        P2AFeedback.open(app: "quickswitch", version: updater.current, lang: uiLang)
    }

    @objc private func toggleLogin(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "设置开机启动失败"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    private let cleaner = ScreenCleaner()

    @objc private func startCleaning() {
        cleaner.start()
    }

    @objc private func ejectDisks() {
        // 推出可能要等磁盘写完缓存，放到后台执行，避免卡住菜单
        DispatchQueue.global(qos: .userInitiated).async {
            let failed = ExternalDisks.ejectAll()
            guard !failed.isEmpty else { return }
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "有磁盘未能推出"
                alert.informativeText = failed.joined(separator: "\n") + "\n\n可能有应用正在使用这些磁盘，关闭后再试。"
                alert.runModal()
            }
        }
    }

    /// 退出投屏：取消所有显示器镜像。AirPlay 连接不会断开，电视会变成扩展屏
    @objc private func stopMirroring() {
        if !Mirroring.stop() {
            let alert = NSAlert()
            alert.messageText = "取消镜像失败"
            alert.informativeText = "可以在「系统设置 → 显示器」里手动断开投屏。"
            alert.runModal()
        }
    }

    /// caffeinate 只能挡住"闲置休眠"，合盖休眠必须用 pmset disablesleep（需要管理员密码）
    private func setCaffeinate(_ on: Bool) {
        guard Lid.setSleepDisabled(on) else { return }   // 用户取消授权就什么也不改
        if on {
            guard caffeinate?.isRunning != true else { return }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
            p.arguments = ["-dis", "-w", "\(ProcessInfo.processInfo.processIdentifier)"]
            try? p.run()
            caffeinate = p
        } else {
            caffeinate?.terminate()
            caffeinate = nil
        }
    }
}

// MARK: - 合盖不休眠

enum Lid {
    static func sleepDisabled() -> Bool {
        sh("pmset -g | awk '/SleepDisabled/ {print $2}'") == "1"
    }

    /// 弹出系统管理员授权框执行 pmset，返回是否成功
    static func setSleepDisabled(_ on: Bool) -> Bool {
        let script = "do shell script \"/usr/bin/pmset -a disablesleep \(on ? 1 : 0)\" with administrator privileges"
        var err: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&err)
        return err == nil && sleepDisabled() == on
    }
}

// MARK: - 屏幕清洁

/// 所有屏幕全黑，屏蔽键盘和鼠标点击，方便擦屏幕和键盘。
/// 退出方式：按住 Esc 2 秒；或 2 分钟后自动退出（防止困住）。
final class CleanWindow: NSWindow {
    var onKeyDown: ((NSEvent) -> Void)?
    var onKeyUp: ((NSEvent) -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func keyDown(with event: NSEvent) { onKeyDown?(event) }      // 吞掉按键
    override func keyUp(with event: NSEvent) { onKeyUp?(event) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool { true } // 吞掉 ⌘ 组合键
}

@MainActor
final class ScreenCleaner {
    private var windows: [CleanWindow] = []
    private var escTimer: Timer?
    private var countdownTimer: Timer?
    private var hintLabels: [NSTextField] = []
    private var remaining = 120
    private let holdSeconds = 2.0
    private let maxSeconds = 120

    var isRunning: Bool { !windows.isEmpty }

    func start() {
        guard !isRunning else { return }
        remaining = maxSeconds

        for screen in NSScreen.screens {
            let w = CleanWindow(contentRect: screen.frame, styleMask: .borderless,
                                backing: .buffered, defer: false, screen: screen)
            w.level = .screenSaver
            w.backgroundColor = .black
            w.isOpaque = true
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            w.setFrame(screen.frame, display: true)
            // 事件拦截不可用时的兜底：窗口自己处理 Esc
            w.onKeyDown = { [weak self] e in
                if e.keyCode == 53 { self?.escDown(isRepeat: e.isARepeat) }
            }
            w.onKeyUp = { [weak self] e in
                if e.keyCode == 53 { self?.escUp() }
            }

            let label = NSTextField(labelWithString: "")
            label.textColor = NSColor(white: 0.35, alpha: 1)
            label.font = .systemFont(ofSize: 16)
            label.alignment = .center
            label.frame = NSRect(x: 0, y: 40, width: screen.frame.width, height: 24)
            w.contentView?.addSubview(label)
            hintLabels.append(label)

            w.orderFrontRegardless()
            windows.append(w)
        }

        NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching,
                                     .disableForceQuit, .disableSessionTermination,
                                     .disableHideApplication, .disableAppleMenu]
        NSApp.activate(ignoringOtherApps: true)
        windows.first?.makeKeyAndOrderFront(nil)
        NSCursor.hide()

        let blocked = installEventTap()
        updateHint(blocked: blocked)

        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.remaining -= 1
                if self.remaining <= 0 { self.stop() } else { self.updateHint(blocked: self.eventTap != nil) }
            }
        }

        if !blocked {
            // 申请辅助功能权限（系统会弹出授权提示），本次先用窗口方式兜底
            let opts = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opts)
        }
    }

    func stop() {
        guard isRunning else { return }
        removeEventTap()
        escTimer?.invalidate(); escTimer = nil
        countdownTimer?.invalidate(); countdownTimer = nil
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        hintLabels.removeAll()
        NSApp.presentationOptions = []
        NSCursor.unhide()
    }

    private func updateHint(blocked: Bool) {
        var text = "屏幕清洁中 · 按住 Esc \(Int(holdSeconds)) 秒退出 · \(remaining) 秒后自动退出"
        if !blocked {
            text += "\n未获得「辅助功能」权限，键盘鼠标可能无法完全屏蔽，请在 系统设置 → 隐私与安全性 → 辅助功能 中允许 QuickSwitch（开关栏）"
        }
        hintLabels.forEach {
            $0.stringValue = text
            $0.maximumNumberOfLines = 2
            $0.frame.size.height = blocked ? 24 : 48
        }
    }

    fileprivate func escDown(isRepeat: Bool) {
        guard !isRepeat, escTimer == nil else { return }
        escTimer = Timer.scheduledTimer(withTimeInterval: holdSeconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    fileprivate func escUp() {
        escTimer?.invalidate(); escTimer = nil
    }

    // MARK: 系统级事件拦截（CGEventTap，需要「辅助功能」权限）

    fileprivate var eventTap: CFMachPort?
    private var tapSource: CFRunLoopSource?

    /// 吞掉所有键盘、鼠标、触控板、媒体键事件。成功返回 true
    private func installEventTap() -> Bool {
        var types: [CGEventType] = [
            .keyDown, .keyUp, .flagsChanged,
            .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
            .otherMouseDown, .otherMouseUp,
            .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
            .mouseMoved, .scrollWheel,
        ]
        // 14 = NX_SYSDEFINED：音量、亮度、播放等媒体键
        if let sys = CGEventType(rawValue: 14) { types.append(sys) }
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }

        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
                                          options: .defaultTap, eventsOfInterest: mask,
                                          callback: cleanerTapCallback, userInfo: me)
        else { return false }

        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
        tapSource = src
        return true
    }

    private func removeEventTap() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let src = tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes) }
        eventTap = nil
        tapSource = nil
    }
}

/// 事件拦截回调（在主线程 RunLoop 上执行）：识别 Esc 长按，其余事件一律丢弃
private func cleanerTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let cleaner = Unmanaged<ScreenCleaner>.fromOpaque(userInfo).takeUnretainedValue()
    return MainActor.assumeIsolated {
        // 系统因超时或用户输入暂停了拦截：立即恢复
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = cleaner.eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return nil
        }
        if type == .keyDown || type == .keyUp {
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            if code == 53 {   // Esc
                if type == .keyDown {
                    cleaner.escDown(isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
                } else {
                    cleaner.escUp()
                }
            }
        }
        return nil   // 吞掉事件
    }
}

// MARK: - 入口

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
