#!/bin/zsh
# 检查更新纯函数的测试：从 main.swift 摘出 UPDATE-PURE 区块，和 update_tests.swift 一起编译运行
set -e
DIR="${0:A:h}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
{ echo 'import Foundation'; sed -n '/UPDATE-PURE-BEGIN/,/UPDATE-PURE-END/p' "$DIR/../main.swift"; } > "$T/pure.swift"
cp "$DIR/update_tests.swift" "$T/main.swift"
swiftc -swift-version 5 "$T/pure.swift" "$T/main.swift" -o "$T/update_tests"
"$T/update_tests"
