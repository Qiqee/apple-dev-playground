#!/usr/bin/env bash
set -euo pipefail
# 注意：所有 xcodebuild ... | tee 步骤必须在调用方或 workflow 中启用 pipefail，
# 否则 tee 的退出码会掩盖 xcodebuild 的失败（GitHub Actions 默认 bash -e 不含 -o pipefail）。
source "$(dirname "$0")/common.sh"

generate_project
BUILD_NUMBER="$(resolve_build_number)"
echo "==> MARKETING_VERSION=1.0.0 CURRENT_PROJECT_VERSION=$BUILD_NUMBER"

BUILD_DIR="build/macos"
LOG_DIR="build/logs"
mkdir -p "$BUILD_DIR" "$LOG_DIR"

xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundMac \
  -configuration Release \
  -destination 'platform=macOS' \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  MARKETING_VERSION=1.0.0 \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  clean build 2>&1 | tee "$LOG_DIR/build-macos.log"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Release/Apple Dev Playground.app"
test -d "$APP_PATH" || { echo "ERROR: 未找到 .app 产物"; exit 1; }

# 未签名应用的 ad-hoc 签名，保证包结构完整（用于本地/GitHub Actions 测试，非分发公证）
echo "==> 执行 ad-hoc 签名（不依赖付费开发者证书）"
codesign --force --deep --sign - "$APP_PATH"
codesign --verify --deep --strict "$APP_PATH" || true

mkdir -p "$BUILD_DIR/artifacts"
cp -R "$APP_PATH" "$BUILD_DIR/artifacts/"

# 生成 zip 归档（保留权限与符号链接）
echo "==> 生成 zip 归档"
(cd "$BUILD_DIR/artifacts" && zip -qry "../AppleDevPlayground-macOS.zip" "Apple Dev Playground.app")

# 尽可能生成 dmg（依赖 hdiutil，macOS 自带；不使用任何安全绕过参数）
if command -v hdiutil >/dev/null 2>&1; then
  echo "==> 生成 dmg 安装包（未公证）"
  hdiutil create -volname "Apple Dev Playground" \
    -srcfolder "$BUILD_DIR/artifacts/Apple Dev Playground.app" \
    -ov -format UDZO "$BUILD_DIR/AppleDevPlayground-macOS.dmg"
fi

echo "==> macOS 构建完成"
ls -lh "$BUILD_DIR"/*.zip "$BUILD_DIR"/*.dmg 2>/dev/null || true
