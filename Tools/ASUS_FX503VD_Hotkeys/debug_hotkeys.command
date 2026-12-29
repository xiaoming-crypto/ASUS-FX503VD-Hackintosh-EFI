#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$SCRIPT_DIR/fx503_hotkeys.m"
APP_BIN="$HOME/Applications/FX503Hotkeys.app/Contents/MacOS/FX503Hotkeys"
AGENT_PLIST="$HOME/Library/LaunchAgents/com.asus.fx503vd.hotkeys.plist"
TMP_BIN="/tmp/fx503_hotkeys_dbg"
WAS_LOADED=0

cleanup() {
    echo ""
    if [ "$WAS_LOADED" -eq 1 ] && [ -f "$AGENT_PLIST" ]; then
        echo "正在恢复后台 FX503Hotkeys 服务..."
        launchctl bootstrap "gui/$(id -u)" "$AGENT_PLIST" 2>/dev/null || launchctl load -w "$AGENT_PLIST" 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM

if launchctl list com.asus.fx503vd.hotkeys >/dev/null 2>&1; then
    WAS_LOADED=1
    echo "临时暂停后台 FX503Hotkeys 服务..."
    launchctl bootout "gui/$(id -u)" "$AGENT_PLIST" 2>/dev/null || launchctl unload "$AGENT_PLIST" 2>/dev/null || true
fi

if [ -x "$APP_BIN" ]; then
    RUN_BIN="$APP_BIN"
else
    if ! command -v clang >/dev/null 2>&1; then
        echo "错误：未找到 clang，请先安装 Command Line Tools 或运行 install_hotkeys.command。"
        exit 1
    fi
    echo "未检测到已安装版本，临时编译到 $TMP_BIN ..."
    clang -O2 -fobjc-arc \
        -framework Cocoa \
        -framework IOKit \
        -framework ApplicationServices \
        "$SRC" -o "$TMP_BIN"
    RUN_BIN="$TMP_BIN"
fi

echo "=== FX503Hotkeys 调试模式 ==="
echo "请依次按下 Fn+F4~F12、Fn+方向键、NumLock、小键盘 Enter 等按键查看 HID 事件。"
echo "按 Ctrl+C 退出调试。"
echo ""

"$RUN_BIN" --debug
