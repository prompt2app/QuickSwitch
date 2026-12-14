#!/bin/zsh
# 编译并安装 QuickSwitch到 /Applications
# 用法：./build.sh                 编译、安装到 /Applications 并启动（会关掉正在运行的 QuickSwitch）
#       OUT=<目录> ./build.sh      只编译到指定目录，不安装、不启动、不杀进程（本地验证用）
set -e
cd "$(dirname "$0")"

APP="build/QuickSwitch.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS"
# 让 Spotlight 不索引编译产物，避免搜索里出现重复的 QuickSwitch.app
touch build/.metadata_never_index

swiftc -O -swift-version 5 main.swift P2AFeedback.swift -o "$APP/Contents/MacOS/QuickSwitch"
cp Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

if [[ -n "$OUT" ]]; then
  mkdir -p "$OUT"
  rm -rf "$OUT/QuickSwitch.app"
  cp -R "$APP" "$OUT/"
  echo "已编译到：$OUT/QuickSwitch.app（未安装）"
  exit 0
fi

pkill -x QuickSwitch 2>/dev/null || true
rm -rf "/Applications/开关栏.app" "/Applications/QuickSwitch.app"
cp -R "$APP" /Applications/
open "/Applications/QuickSwitch.app"
echo "已安装并启动：/Applications/QuickSwitch.app"
