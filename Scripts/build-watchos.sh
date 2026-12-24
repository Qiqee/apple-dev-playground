#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/common.sh"

generate_project
BUILD_NUMBER="$(resolve_build_number)"
WATCH_INFO="$(select_watch_simulator)"
WATCH_NAME="${WATCH_INFO%%|*}"
WATCH_REST="${WATCH_INFO#*|}"
WATCH_UDID="${WATCH_REST%%|*}"
WATCH_OS="${WATCH_REST#*|}"
echo "==> 自动选择 Apple Watch 模拟器: $WATCH_NAME ($WATCH_UDID, watchOS $WATCH_OS)"
echo "==> MARKETING_VERSION=1.0.0 CURRENT_PROJECT_VERSION=$BUILD_NUMBER"

BUILD_DIR="build/watchos"
LOG_DIR="build/logs"
mkdir -p "$BUILD_DIR" "$LOG_DIR"

xcodebuild \
  -project AppleDevPlayground.xcodeproj \
  -scheme AppleDevPlaygroundWatch \
  -configuration Debug \
  -sdk watchsimulator \
  -destination "platform=watchOS Simulator,id=$WATCH_UDID" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  MARKETING_VERSION=1.0.0 \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  clean build 2>&1 | tee "$LOG_DIR/build-watchos.log"

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Debug-watchsimulator/Apple Dev Playground.app"
test -d "$APP_PATH" || { echo "ERROR: 未找到 watchOS 模拟器 .app 产物"; exit 1; }

mkdir -p "$BUILD_DIR/artifacts"
cp -R "$APP_PATH" "$BUILD_DIR/artifacts/"
(cd "$BUILD_DIR/artifacts" && zip -qry "../AppleDevPlayground-watchOS-Simulator.zip" "Apple Dev Playground.app")

echo "==> watchOS 模拟器构建完成"
ls -lh "$BUILD_DIR"/*.zip
