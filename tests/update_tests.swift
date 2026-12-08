// 检查更新纯函数的测试，用 tests/run.sh 运行
import Foundation

var failures = 0
func expect(_ ok: Bool, _ what: String, line: Int = #line) {
    if !ok { failures += 1; print("✗ 第 \(line) 行：\(what)") }
}

// 版本比较
expect(isNewerVersion("1.10.0", than: "1.9.0"), "1.10.0 > 1.9.0")
expect(!isNewerVersion("1.9.0", than: "1.10.0"), "1.9.0 < 1.10.0")
expect(isNewerVersion("1.1.3", than: "1.1.2"), "1.1.3 > 1.1.2")
expect(!isNewerVersion("1.1.2", than: "1.1.2"), "相同版本不算新")
expect(!isNewerVersion("1.2", than: "1.2.0") && !isNewerVersion("1.2.0", than: "1.2"), "1.2 == 1.2.0")
expect(isNewerVersion("1.2.1", than: "1.2"), "1.2.1 > 1.2")
expect(isNewerVersion("2.0", than: "1.99.99"), "2.0 > 1.99.99")
expect(isNewerVersion("v1.2.0", than: "1.1.9"), "忽略开头的 v")
expect(!isNewerVersion("1.2.0-beta", than: "1.2.0"), "忽略 -beta 后缀")
expect(!isNewerVersion("1.0.0", than: "1.1.2"), "旧版本不算新")
expect(versionParts("1.10.0") == [1, 10, 0], "versionParts")

// 解析 latest.json
let sample = """
{ "slug": "x", "name": "X", "version": "1.1.3", "date": "2026-12-07",
  "notes": { "zh": ["一", "二", "三", "四"], "en": ["one"], "ja": [] },
  "page": { "zh": "https://prompt2app.dev/apps/x/", "en": "https://prompt2app.dev/en/apps/x/" },
  "downloads": { "mac-arm64": "https://example.com/x-arm64.zip", "mac-x64": "https://example.com/x-x64.zip" } }
""".data(using: .utf8)!
let r = parseLatestRelease(sample)
expect(r?.version == "1.1.3", "解析版本号")
expect(parseLatestRelease(#"{"version":"2.0.0"}"#.data(using: .utf8)!)?.version == "2.0.0", "只有 version 也能解析")
expect(parseLatestRelease(#"{"name":"x"}"#.data(using: .utf8)!) == nil, "缺少 version")
expect(parseLatestRelease(#"{"version":"abc"}"#.data(using: .utf8)!) == nil, "版本号无效")
expect(parseLatestRelease(#"{"version":""}"#.data(using: .utf8)!) == nil, "版本号为空")
expect(parseLatestRelease("<html>404 Not Found</html>".data(using: .utf8)!) == nil, "404 页面")
expect(parseLatestRelease(Data()) == nil, "空内容")

// 语言
expect(updateLanguage(["zh-Hans-CN"]) == "zh", "简体中文")
expect(updateLanguage(["zh-Hant-TW"]) == "zh", "繁体中文")
expect(updateLanguage(["en-US", "zh-Hans"]) == "en", "英文")
expect(updateLanguage(["ja-JP"]) == "ja", "日文")
expect(updateLanguage(["de-DE", "en"]) == "zh", "其他语言用中文")
expect(updateLanguage([]) == "zh", "没有首选语言")

// 更新说明
if let r {
    expect(releaseNotes(r, lang: "zh") == ["一", "二", "三"], "最多 3 条")
    expect(releaseNotes(r, lang: "en") == ["one"], "英文说明")
    expect(releaseNotes(r, lang: "ja") == ["一", "二", "三"], "日文为空时用中文")
    expect(releaseNotes(r, lang: "ko") == ["一", "二", "三"], "没有的语言用中文")
}

// 下载地址
if let r {
    expect(releaseURL(r, lang: "zh", arm64: true, slug: "x").absoluteString == "https://example.com/x-arm64.zip", "arm64 包")
    expect(releaseURL(r, lang: "zh", arm64: false, slug: "x").absoluteString == "https://example.com/x-x64.zip", "x64 包")
}
let pageOnly = parseLatestRelease(#"{"version":"2.0.0","page":{"zh":"https://p/zh","en":"https://p/en"},"downloads":{"mac-arm64":"https://d/arm"}}"#.data(using: .utf8)!)!
expect(releaseURL(pageOnly, lang: "en", arm64: false, slug: "x").absoluteString == "https://p/en", "没有本机架构的包时用介绍页")
expect(releaseURL(pageOnly, lang: "ja", arm64: false, slug: "x").absoluteString == "https://p/zh", "介绍页没有当前语言时用中文")
let bare = parseLatestRelease(#"{"version":"2.0.0","downloads":{"mac-arm64":"file:///etc/passwd"},"page":{"zh":"javascript:alert(1)"}}"#.data(using: .utf8)!)!
expect(releaseURL(bare, lang: "zh", arm64: true, slug: "x").absoluteString == "https://prompt2app.dev/apps/x/", "非 http(s) 地址不打开，改用官网")

if failures == 0 { print("✓ 检查更新：全部测试通过") } else { print("✗ \(failures) 项失败"); exit(1) }
