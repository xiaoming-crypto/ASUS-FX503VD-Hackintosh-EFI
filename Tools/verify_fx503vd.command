#!/bin/bash
# verify_fx503vd.command
# Read-only, zero-sudo comprehensive diagnostic script for ASUS FX503VD Hackintosh (macOS Ventura 13.x / OpenCore 1.0.8)

set -u

REPORT="$HOME/Desktop/FX503VD_Test_Report.txt"
PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0

# Colors (ANSI)
C_GREEN='\033[0;32m'
C_YELLOW='\033[1;33m'
C_RED='\033[0;31m'
C_CYAN='\033[0;36m'
C_RESET='\033[0m'

# Initialize report file
: > "$REPORT"

log_raw() {
    printf "%s\n" "$1" | tee -a "$REPORT"
}

section() {
    local title="$1"
    printf "\n${C_CYAN}=== %s ===${C_RESET}\n" "$title"
    printf "\n=== %s ===\n" "$title" >> "$REPORT"
}

pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf "${C_GREEN}[PASS]${C_RESET} %s\n" "$1"
    printf "[PASS] %s\n" "$1" >> "$REPORT"
}

warn() {
    WARN_COUNT=$((WARN_COUNT + 1))
    printf "${C_YELLOW}[WARN]${C_RESET} %s\n" "$1"
    printf "[WARN] %s\n" "$1" >> "$REPORT"
}

fail() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf "${C_RED}[FAIL]${C_RESET} %s\n" "$1"
    printf "[FAIL] %s\n" "$1" >> "$REPORT"
}

info() {
    printf "[INFO] %s\n" "$1"
    printf "[INFO] %s\n" "$1" >> "$REPORT"
}

# Preload loaded kexts once
KEXTS="$(/usr/bin/kmutil showloaded 2>/dev/null || /usr/sbin/kextstat 2>/dev/null || true)"

check_kext() {
    local bundle="$1"
    local label="${2:-$1}"
    if printf "%s\n" "$KEXTS" | grep -q "$bundle"; then
        local ver
        ver="$(printf "%s\n" "$KEXTS" | grep "$bundle" | head -n 1 | sed -E 's/.*\(([^)]+)\).*/\1/' || true)"
        pass "$label 已加载 (${ver:-unknown})"
    else
        fail "$label 未加载 ($bundle)"
    fi
}

check_kext_warn() {
    local bundle="$1"
    local label="${2:-$1}"
    if printf "%s\n" "$KEXTS" | grep -q "$bundle"; then
        local ver
        ver="$(printf "%s\n" "$KEXTS" | grep "$bundle" | head -n 1 | sed -E 's/.*\(([^)]+)\).*/\1/' || true)"
        pass "$label 已加载 (${ver:-unknown})"
    else
        warn "$label 未加载 ($bundle)"
    fi
}

log_raw "ASUS FX503VD Hackintosh 自动化体检报告"
log_raw "生成时间: $(date '+%Y-%m-%d %H:%M:%S')"
log_raw "报告路径: $REPORT"

# ------------------------------------------------------------------
# 1. 系统、OpenCore 与安全
# ------------------------------------------------------------------
section "1. 系统与 OpenCore / 安全"

MACOS_VER="$(/usr/bin/sw_vers -productVersion 2>/dev/null || echo unknown)"
MACOS_BUILD="$(/usr/bin/sw_vers -buildVersion 2>/dev/null || echo unknown)"
info "macOS 版本: $MACOS_VER ($MACOS_BUILD)"

OC_VER="$(/usr/sbin/nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:opencore-version 2>/dev/null | awk '{print $2}' || true)"
if [ -n "$OC_VER" ]; then
    if printf "%s" "$OC_VER" | grep -q "REL-108"; then
        pass "OpenCore 版本: $OC_VER"
    else
        warn "OpenCore 版本不是预期 REL-108: $OC_VER"
    fi
else
    warn "未能读取 OpenCore 版本 NVRAM 变量"
fi

HW_MODEL="$(/usr/sbin/sysctl -n hw.model 2>/dev/null || echo unknown)"
if [ "$HW_MODEL" = "MacBookPro14,3" ]; then
    pass "SMBIOS 机型: $HW_MODEL"
else
    warn "SMBIOS 机型非 MacBookPro14,3: $HW_MODEL"
fi

SIP_STATUS="$(/usr/bin/csrutil status 2>/dev/null || echo unknown)"
if printf "%s" "$SIP_STATUS" | grep -qi "enabled"; then
    pass "SIP 状态: $SIP_STATUS"
else
    warn "SIP 状态非 enabled: $SIP_STATUS"
fi

BOOT_ARGS="$(/usr/sbin/nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args 2>/dev/null | cut -f2- || true)"
info "boot-args: ${BOOT_ARGS:-<empty>}"
for arg in "-wegnoegpu" "igfxonln=1" "alctsel=1" "alcverbs=1" "-vi2c-force-polling" "-btlfxa2dpcheck"; do
    if printf "%s" "$BOOT_ARGS" | grep -q -- "$arg"; then
        pass "boot-args 含 $arg"
    else
        warn "boot-args 缺少 $arg"
    fi
done

PREV_LANG="$(/usr/sbin/nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:prev-lang:kbd 2>/dev/null | cut -f2- || true)"
if printf "%s" "$PREV_LANG" | grep -q "zh-Hans:252"; then
    pass "恢复界面语言 prev-lang:kbd = $PREV_LANG"
else
    warn "prev-lang:kbd 非 zh-Hans:252: ${PREV_LANG:-<empty>}"
fi

if [ -f "/Library/LaunchDaemons/com.black-dragon74.ALCPlugFix.plist" ] || [ -f "/usr/local/bin/ALCPlugFix" ]; then
    warn "检测到旧实验 ALCPlugFix 文件残留（推荐 clean layout-id = 33 时可按 README/指令卸载）"
else
    pass "旧实验 ALCPlugFix LaunchDaemon 已清理"
fi

# ------------------------------------------------------------------
# 2. CPU 与电源管理
# ------------------------------------------------------------------
section "2. CPU 与电源管理"

CPU_BRAND="$(/usr/sbin/sysctl -n machdep.cpu.brand_string 2>/dev/null || echo unknown)"
CPU_CORES="$(/usr/sbin/sysctl -n hw.ncpu 2>/dev/null || echo unknown)"
info "CPU: $CPU_BRAND ($CPU_CORES 逻辑核心)"

if printf "%s\n" "$KEXTS" | grep -q "X86PlatformPlugin"; then
    pass "X86PlatformPlugin 已加载（原生变频正常）"
elif /usr/sbin/ioreg -rn X86PlatformPlugin 2>/dev/null | grep -q "X86PlatformPlugin"; then
    pass "X86PlatformPlugin 节点已激活"
else
    warn "未检测到 X86PlatformPlugin，请确认 SSDT-PLUG 生效"
fi

check_kext "org.lvs1974.driver.CpuTscSync" "CpuTscSync"
check_kext "com.1Revenger1.ECEnabler" "ECEnabler"
check_kext_warn "as.lvs1974.HibernationFixup" "HibernationFixup"
check_kext_warn "com.khronokernel.FeatureUnlock" "FeatureUnlock"
if printf "%s" "$KEXTS" | grep -q "org.acidanthera.NVMeFix"; then
    pass "NVMeFix 已加载"
else
    info "NVMeFix 未加载（本机为 SATA M.2 SSD，不挂载 NVMeFix 属正常）"
fi

# ------------------------------------------------------------------
# 3. 显卡、显示与亮度
# ------------------------------------------------------------------
section "3. 显卡、显示与亮度"

DISPLAY_INFO="$(/usr/sbin/system_profiler SPDisplaysDataType 2>/dev/null || true)"
if printf "%s" "$DISPLAY_INFO" | grep -qi "Intel HD Graphics 630"; then
    pass "核显 Intel HD Graphics 630 已识别"
else
    fail "未识别到 Intel HD Graphics 630"
fi

if printf "%s" "$DISPLAY_INFO" | grep -qi "Metal"; then
    METAL_LINE="$(printf "%s\n" "$DISPLAY_INFO" | grep -i "Metal" | head -n 1 | sed 's/^[[:space:]]*//')"
    pass "Metal 硬件加速: $METAL_LINE"
else
    fail "未检测到 Metal 硬件加速"
fi

if printf "%s" "$DISPLAY_INFO" | grep -qiE "NVIDIA|GTX 1050"; then
    fail "检测到 NVIDIA / GTX 1050 未被完全屏蔽！"
else
    pass "独立显卡 NVIDIA GTX 1050 已成功屏蔽"
fi

RES_LINE="$(printf "%s\n" "$DISPLAY_INFO" | grep -i "Resolution:" | head -n 1 | sed 's/^[[:space:]]*//' || true)"
[ -n "$RES_LINE" ] && info "当前显示分辨率: $RES_LINE"

if /usr/sbin/ioreg -rn AppleBacklightDisplay 2>/dev/null | grep -q "AppleBacklightDisplay"; then
    pass "AppleBacklightDisplay 已激活（屏幕亮度滑块可用）"
else
    fail "未检测到 AppleBacklightDisplay"
fi

if /usr/sbin/ioreg -rn PNLF 2>/dev/null | grep -q "PNLF"; then
    pass "PNLF ACPI 设备已加载"
else
    fail "未检测到 PNLF ACPI 设备"
fi

if /usr/sbin/ioreg -rn ALS0 2>/dev/null | grep -q "ALS0"; then
    pass "ALS0 环境光节点已加载"
else
    warn "未检测到 ALS0 节点"
fi

if /usr/sbin/ioreg -rn IGPU 2>/dev/null | grep -q "enable-backlight-smoother"; then
    pass "enable-backlight-smoother 平滑亮度过渡已注入"
else
    warn "未在 IGPU 节点检测到 enable-backlight-smoother"
fi

check_kext "as.acidanthera.BrightnessKeys" "BrightnessKeys"
check_kext "ru.usrsse2.SMCLightSensor" "SMCLightSensor"

# ------------------------------------------------------------------
# 4. 声卡与麦克风 (ALC295 layout-id = 33)
# ------------------------------------------------------------------
section "4. 声卡与麦克风 (Realtek ALC295)"

check_kext "as.vit9696.AppleALC" "AppleALC"

CODEC_ID="$(/usr/sbin/ioreg -rxn IOHDACodecDevice 2>/dev/null | grep -i "IOHDACodecVendorID" | head -n 1 | sed 's/.*= //' || true)"
if printf "%s" "$CODEC_ID" | grep -qi "0x10ec0295"; then
    pass "声卡芯片 IOHDACodecVendorID = $CODEC_ID (ALC295)"
else
    warn "声卡芯片异常或未找到: ${CODEC_ID:-<none>}"
fi

LAYOUT_RAW="$(/usr/sbin/ioreg -rn HDEF 2>/dev/null | grep -i '"layout-id"' | head -n 1 | sed 's/.*= //' || true)"
if printf "%s" "$LAYOUT_RAW" | grep -qi "21000000"; then
    pass "HDEF layout-id = $LAYOUT_RAW (33)"
elif printf "%s" "$LAYOUT_RAW" | grep -qi "07000000"; then
    pass "HDEF layout-id = $LAYOUT_RAW (AppleALC/MacBookPro14,3 内部映射值，实际运行 layout-id 33)"
else
    warn "HDEF layout-id 非预期 33 (<21000000>): ${LAYOUT_RAW:-<none>}"
fi

AUDIO_INFO="$(/usr/sbin/system_profiler SPAudioDataType 2>/dev/null || true)"
if printf "%s" "$AUDIO_INFO" | grep -qi "Internal Speakers"; then
    pass "系统已识别内建扬声器 (Internal Speakers)"
else
    fail "未检测到内建扬声器 (Internal Speakers)"
fi

if printf "%s" "$AUDIO_INFO" | grep -qi "Internal Microphone"; then
    pass "系统已识别内建麦克风 (Internal Microphone)"
else
    fail "未检测到内建麦克风 (Internal Microphone)"
fi

# ------------------------------------------------------------------
# 5. 网络与蓝牙
# ------------------------------------------------------------------
section "5. 网络与蓝牙"

check_kext "com.zxystd.AirportItlwm" "AirportItlwm (Intel Wi-Fi)"
check_kext "com.insanelymac.RealtekRTL8111" "RealtekRTL8111 (有线网卡)"
check_kext "com.zxystd.IntelBluetoothFirmware" "IntelBluetoothFirmware"
check_kext "com.zxystd.IntelBTPatcher" "IntelBTPatcher"
check_kext "as.acidanthera.BlueToolFixup" "BlueToolFixup"

WIFI_DEV="$(/usr/sbin/networksetup -listallhardwareports 2>/dev/null | awk '/Wi-Fi|AirPort/{f=1} f && /Device:/{print $2; exit}' || true)"
if [ -n "$WIFI_DEV" ]; then
    WIFI_PWR="$(/usr/sbin/networksetup -getairportpower "$WIFI_DEV" 2>/dev/null || true)"
    pass "Wi-Fi 接口 $WIFI_DEV 状态: $WIFI_PWR"
else
    fail "未检测到 Wi-Fi 硬件接口"
fi

BT_INFO="$(/usr/sbin/system_profiler SPBluetoothDataType 2>/dev/null || true)"
if printf "%s" "$BT_INFO" | grep -qiE "State: On|Bluetooth Power: On"; then
    pass "蓝牙控制器已开启"
elif printf "%s" "$BT_INFO" | grep -qi "State: Off"; then
    warn "蓝牙控制器当前处于关闭状态"
else
    warn "未确认蓝牙开关状态"
fi

for bkey in "bluetoothExternalDongleFailed" "bluetoothInternalControllerInfo"; do
    if /usr/sbin/nvram "7C436110-AB2A-4BBB-A880-FE41995C9F82:$bkey" >/dev/null 2>&1; then
        pass "NVRAM 蓝牙键值 $bkey 已注入"
    else
        warn "未检测到 NVRAM 蓝牙键值 $bkey"
    fi
done

# ------------------------------------------------------------------
# 6. 输入设备与热键
# ------------------------------------------------------------------
section "6. 输入设备与热键"

USB_INFO="$(/usr/sbin/ioreg -p IOUSB -l -w 0 2>/dev/null || true)"
if printf "%s" "$USB_INFO" | grep -q "ITE Device(8910)"; then
    pass "内置 USB 键盘 ITE Device(8910) (0x0B05:0x1869) 已识别"
else
    fail "未检测到 ITE Device(8910) 内置键盘"
fi

if [ -d "$HOME/Applications/FX503Hotkeys.app" ]; then
    pass "FX503Hotkeys.app 已安装 ($HOME/Applications/FX503Hotkeys.app)"
else
    warn "FX503Hotkeys.app 尚未安装（可运行 Tools/ASUS_FX503VD_Hotkeys/install_hotkeys.command）"
fi

if /bin/launchctl list com.asus.fx503vd.hotkeys >/dev/null 2>&1; then
    pass "FX503Hotkeys 守护服务 (com.asus.fx503vd.hotkeys) 正在运行"
else
    warn "FX503Hotkeys 守护服务未在运行"
fi

check_kext "com.alexandred.VoodooI2C" "VoodooI2C"
check_kext "com.alexandred.VoodooI2CHID" "VoodooI2CHID"
check_kext "me.kishorprins.VoodooInput" "VoodooInput"

# ------------------------------------------------------------------
# 7. 存储、USB、摄像头与读卡器
# ------------------------------------------------------------------
section "7. 存储、USB、摄像头与读卡器"

STORAGE_INFO="$(/usr/sbin/system_profiler SPNVMeDataType SPSerialATADataType 2>/dev/null || true)"
TRIM_LINE="$(printf "%s\n" "$STORAGE_INFO" | grep -i "TRIM Support:" | head -n 1 | sed 's/^[[:space:]]*//' || true)"
if printf "%s" "$TRIM_LINE" | grep -qi "Yes"; then
    pass "SSD $TRIM_LINE"
elif [ -n "$TRIM_LINE" ]; then
    warn "SSD $TRIM_LINE（需启用 ThirdPartyDrives）"
else
    info "未能读取 SSD TRIM 状态"
fi

check_kext "com.dhinakg.USBToolBox.kext" "USBToolBox"
if printf "%s\n" "$KEXTS" | grep -qE "com\.apple\.driver\.usb\.AppleUSBXHCI|com\.apple\.driver\.usb\.AppleUSBXHCIPCI"; then
    pass "AppleUSBXHCI / AppleUSBXHCIPCI 已加载"
else
    warn "未检测到 AppleUSBXHCI / AppleUSBXHCIPCI"
fi

if printf "%s" "$USB_INFO" | grep -qiE "UVC|WebCam|Camera"; then
    CAM_NAME="$(printf "%s\n" "$USB_INFO" | grep -iE '"USB Product Name".*(UVC|WebCam|Camera)' | head -n 1 | sed 's/.*= "//;s/"$//' || true)"
    pass "内置摄像头已识别: ${CAM_NAME:-UVC Camera}"
else
    warn "未在 USB 总线上检测到内置摄像头"
fi

check_kext_warn "science.firewolf.rtsx" "RealtekCardReader"
check_kext_warn "science.firewolf.rtsf" "RealtekCardReaderFriend"

# ------------------------------------------------------------------
# 8. 电池与 SMC 传感器
# ------------------------------------------------------------------
section "8. 电池与 SMC 传感器"

check_kext "as.vit9696.VirtualSMC" "VirtualSMC"
check_kext "ru.usrsse2.SMCBatteryManager" "SMCBatteryManager"
check_kext "as.vit9696.SMCProcessor" "SMCProcessor"
check_kext "ru.joedm.SMCSuperIO" "SMCSuperIO"

BATT_OUT="$(/usr/bin/pmset -g batt 2>/dev/null || true)"
if printf "%s" "$BATT_OUT" | grep -q "InternalBattery"; then
    pass "电池状态正常: $(printf "%s\n" "$BATT_OUT" | grep "InternalBattery" | head -n 1 | sed 's/^[[:space:]]*//')"
else
    warn "未检测到 InternalBattery 信息"
fi

# ------------------------------------------------------------------
# 9. 睡眠与电源策略
# ------------------------------------------------------------------
section "9. 睡眠与电源策略"

PM_OUT="$(/usr/bin/pmset -g 2>/dev/null || true)"
for key in hibernatemode standby autopoweroff powernap proximitywake; do
    val="$(printf "%s\n" "$PM_OUT" | awk -v k="$key" '$1==k {print $2; exit}' || true)"
    info "pmset $key = ${val:-<unset>}"
done

ASSERT_OUT="$(/usr/bin/pmset -g assertions 2>/dev/null | grep -E "PreventUserIdleSystemSleep[[:space:]]+1" || true)"
if [ -n "$ASSERT_OUT" ]; then
    warn "存在阻止系统空闲睡眠的锁 (PreventUserIdleSystemSleep = 1)，请按需排查:"
    printf "%s\n" "$ASSERT_OUT" | tee -a "$REPORT"
else
    pass "无异常 PreventUserIdleSystemSleep 睡眠锁"
fi

# ------------------------------------------------------------------
# 10. 交互式快速音视频自检（可选）
# ------------------------------------------------------------------
section "10. 交互式快速音视频自检（可选）"

INPUT_VOL="$(/usr/bin/osascript -e 'input volume of (get volume settings)' 2>/dev/null || echo unknown)"
OUTPUT_VOL="$(/usr/bin/osascript -e 'output volume of (get volume settings)' 2>/dev/null || echo unknown)"
info "当前输出音量: $OUTPUT_VOL% | 当前麦克风输入音量: $INPUT_VOL%"

printf "\n是否播放一次系统测试音 (Glass.aiff) 以验证外放？[y/N]: "
read -r PLAY_ANS || PLAY_ANS=""
if [ "$PLAY_ANS" = "y" ] || [ "$PLAY_ANS" = "Y" ]; then
    if [ -f "/System/Library/Sounds/Glass.aiff" ]; then
        /usr/bin/afplay "/System/Library/Sounds/Glass.aiff" 2>/dev/null && info "测试音播放完成，请确认听到清脆提示音。" || warn "播放测试音失败"
    else
        warn "未找到 /System/Library/Sounds/Glass.aiff"
    fi
else
    info "已跳过播放测试音"
fi

# ------------------------------------------------------------------
# 汇总
# ------------------------------------------------------------------
section "测试汇总"
log_raw "通过 [PASS]: $PASS_COUNT | 警告 [WARN]: $WARN_COUNT | 失败 [FAIL]: $FAIL_COUNT"
log_raw "完整报告已保存至: $REPORT"
log_raw "（若发现 WARN 或 FAIL，可直接把桌面 FX503VD_Test_Report.txt 内容发给我分析）"
