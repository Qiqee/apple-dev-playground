#!/usr/bin/env bash
# 将已编译的 macOS .app 打包为 zip / dmg（未签名、未公证）
set -euo pipefail

APP_PATH="${1:-build/macos/DerivedData/Build/Products/Release/Apple Dev Playground.app}"
OUT_DIR="${2:-build/macos}"
LOG_DIR="build/logs"
mkdir -p "$OUT_DIR" "$LOG_DIR"

test -d "$APP_PATH" || { echo "ERROR: 未找到 $APP_PATH"; exit 1; }

echo "==>  Ad-hoc 签名: $APP_PATH"
codesign --force --deep --sign - "$APP_PATH"
codesign --verify --deep --strict "$APP_PATH" || true

cp -R "$APP_PATH" "$OUT_DIR/Apple Dev Playground.app"
(cd "$OUT_DIR" && zip -qry "AppleDevPlayground-macOS.zip" "Apple Dev Playground.app")

if command -v hdiutil >/dev/null 2>&1; then
  hdiutil create -volname "Apple Dev Playground" \
    -srcfolder "$OUT_DIR/Apple Dev Playground.app" \
    -ov -format UDZO "$OUT_DIR/AppleDevPlayground-macOS.dmg"
fi

echo "==> 打包完成（注意：未公证应用受 Gatekeeper 限制）"
