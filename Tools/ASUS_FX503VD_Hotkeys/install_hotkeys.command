#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$SCRIPT_DIR/fx503_hotkeys.m"
APP_DIR="$HOME/Applications/FX503Hotkeys.app"
BIN_DIR="$APP_DIR/Contents/MacOS"
BIN_PATH="$BIN_DIR/FX503Hotkeys"
INFO_PLIST="$APP_DIR/Contents/Info.plist"
AGENT_DIR="$HOME/Library/LaunchAgents"
AGENT_ID="com.asus.fx503vd.hotkeys"
AGENT_PLIST="$AGENT_DIR/$AGENT_ID.plist"
LOG_FILE="/tmp/fx503_hotkeys.log"

echo "=== 安装 ASUS FX503VD 原生热键守护程序 (FX503Hotkeys) ==="

if ! xcode-select -p >/dev/null 2>&1 || ! command -v clang >/dev/null 2>&1; then
    echo "未检测到 Command Line Tools (clang)。"
    echo "正在弹出安装向导，请点击安装并在完成后重新双击运行本脚本..."
    xcode-select --install || true
    exit 1
fi

if [ ! -f "$SRC" ]; then
    echo "错误：未找到源码文件 $SRC"
    exit 1
fi

echo "1/4 编译 FX503Hotkeys..."
mkdir -p "$BIN_DIR"
clang -O2 -fobjc-arc \
    -framework Cocoa \
    -framework IOKit \
    -framework ApplicationServices \
    "$SRC" -o "$BIN_PATH"
chmod +x "$BIN_PATH"

cat > "$INFO_PLIST" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>FX503Hotkeys</string>
    <key>CFBundleIdentifier</key>
    <string>com.asus.fx503vd.hotkeys</string>
    <key>CFBundleName</key>
    <string>FX503Hotkeys</string>
    <key>CFBundleDisplayName</key>
    <string>FX503Hotkeys</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

echo "2/4 执行本地 ad-hoc 签名..."
codesign --force --deep --sign - "$APP_DIR"

echo "3/4 配置开机自启 LaunchAgent..."
mkdir -p "$AGENT_DIR"
cat > "$AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$AGENT_ID</string>
    <key>ProgramArguments</key>
    <array>
        <string>$BIN_PATH</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardErrorPath</key>
    <string>$LOG_FILE</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)" "$AGENT_PLIST" 2>/dev/null || launchctl unload "$AGENT_PLIST" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$AGENT_PLIST" 2>/dev/null || launchctl load -w "$AGENT_PLIST"

echo "4/4 完成！正在打开「隐私与安全性 -> 输入监控」..."
echo ""
echo "================================================================"
echo "请按以下步骤授权（只需一次）："
echo "  1. 在「输入监控 (Input Monitoring)」中点击 + 号，"
echo "     添加 $APP_DIR 并勾选启用。"
echo "  2. 在「辅助功能 (Accessibility)」中也添加 $APP_DIR 并勾选启用。"
echo "     （用于模拟原生屏幕亮度加减按键）"
echo "  3. 授权完成后，重新注销登录或重启一次即可正常使用所有 Fn 热键。"
echo "  4. 若想查看原始按键事件，请双击运行 debug_hotkeys.command。"
echo "================================================================"

open "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent" 2>/dev/null || true
