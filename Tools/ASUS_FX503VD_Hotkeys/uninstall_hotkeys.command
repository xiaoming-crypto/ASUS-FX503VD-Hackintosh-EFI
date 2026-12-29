#!/bin/bash
set -euo pipefail

APP_DIR="$HOME/Applications/FX503Hotkeys.app"
AGENT_PLIST="$HOME/Library/LaunchAgents/com.asus.fx503vd.hotkeys.plist"

echo "=== 卸载 FX503Hotkeys ==="
if [ -f "$AGENT_PLIST" ]; then
    launchctl bootout "gui/$(id -u)" "$AGENT_PLIST" 2>/dev/null || launchctl unload "$AGENT_PLIST" 2>/dev/null || true
    rm -f "$AGENT_PLIST"
    echo "已移除 LaunchAgent: $AGENT_PLIST"
fi

if [ -d "$APP_DIR" ]; then
    rm -rf "$APP_DIR"
    echo "已移除应用: $APP_DIR"
fi

echo "卸载完成。"
