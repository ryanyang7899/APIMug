#!/usr/bin/env bash
# 把已构建的 APIMug.app 打包成 DMG（含 /Applications 快捷方式，拖入即安装；
# 卷图标使用 icon/dmg-icon.png）
# macOS 27 起 hdiutil create/attach/detach/convert 已弃用，改用 diskutil image ...
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:-1.3.0}"
APP="build/APIMug.app"
if [[ ! -d "$APP" ]]; then
  echo "未找到 $APP，请先运行 ./build.sh $VERSION 构建应用"
  exit 1
fi

# DMG 卷图标：优先用 icon/dmg-icon.png（转 icns），否则用应用图标
DMG_ICON_PNG="icon/dmg-icon.png"
APP_ICON="$APP/Contents/Resources/AppIcon.icns"
VOLUME_ICON="build/.volume-icon.icns"
STAGE="/tmp/dmg-stage"
FINAL_DMG="build/APIMug-v$VERSION-macOS.dmg"

# 把 PNG 转成 icns（iconset 目录必须用项目内路径 —— iconutil 在 /tmp 下会报 Invalid Iconset）
make_icns() {  # $1=png  $2=输出 icns
  local iconset="build/dmg-icon.iconset"
  rm -rf "$iconset" && mkdir -p "$iconset"
  for spec in "16 icon_16x16" "32 icon_16x16@2x" "32 icon_32x32" "64 icon_32x32@2x" \
              "128 icon_128x128" "256 icon_128x128@2x" "256 icon_256x256" \
              "512 icon_256x256@2x" "512 icon_512x512" "1024 icon_512x512@2x"; do
    read -r size name <<< "$spec"
    sips -z "$size" "$size" "$1" --out "$iconset/$name.png" >/dev/null 2>&1
  done
  iconutil -c icns "$iconset" -o "$2"
  rm -rf "$iconset"
}

# 生成卷图标 icns
if [[ -f "$DMG_ICON_PNG" ]]; then
  make_icns "$DMG_ICON_PNG" "$VOLUME_ICON"
  echo "使用 icon/dmg-icon.png 作为卷图标"
else
  cp "$APP_ICON" "$VOLUME_ICON"
  echo "使用应用图标作为卷图标"
fi

# 1. 暂存目录：app + /Applications 快捷方式 + 卷图标
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp "$VOLUME_ICON" "$STAGE/.VolumeIcon.icns"
SetFile -a C "$STAGE"   # 卷根目录打「自定义图标」标志（随目录一起写入 DMG）

# 2. 直接用 diskutil 生成最终压缩 DMG（UDZO）
rm -f "$FINAL_DMG"
diskutil image create from --format UDZO --volumeName "APIMug" "$STAGE" "$FINAL_DMG"

rm -f "$VOLUME_ICON"
rm -rf "$STAGE"

echo "已生成 $FINAL_DMG"
