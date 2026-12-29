# ASUS FX503VD Hackintosh OpenCore EFI

[![macOS](https://img.shields.io/badge/macOS-Ventura%20(13.x)-lightgrey.svg)](https://www.apple.com/macos/ventura/)
[![OpenCore](https://img.shields.io/badge/OpenCore-1.0.8%20RELEASE-blue.svg)](https://github.com/acidanthera/OpenCorePkg)

本项目提供 **华硕 ASUS FX503VD** 笔记本电脑的 **OpenCore 1.0.8 (RELEASE)** 引导配置文件 (EFI) 及配套原生热键守护工具，已在 **macOS Ventura (13.7.x)** 下完成实测验证。

## 💻 硬件配置与驱动状态 (Hardware Specifications)

| 组件 (Component) | 型号 / 驱动 (Model / Kexts) | 状态 (Status) |
| --- | --- | --- |
| **电脑型号 (Laptop)** | 华硕 ASUS FX503VD | ✅ 第一启动项直接冷启动 + 图形菜单正常（已隐藏无效鼠标指针） |
| **处理器 (CPU)** | Intel Core i7-7700HQ @ 2.80GHz | ✅ `SSDT-PLUG` + `CpuTscSync 1.1.2` |
| **核心显卡 (iGPU)** | Intel HD Graphics 630 | ✅ QE/CI 加速（Metal 3）、亮度滑块、**平滑亮度过渡与自动亮度**（`SMCLightSensor` + `SSDT-ALS0`）均正常（已配核显 HDMI 2.0 补丁 `con2` HDMI + `enable-hdmi20` + `igfxonln=1`，**未实测外接显示器**；若个别批次物理 HDMI 接在独显上则需 USB DisplayLink） |
| **独立显卡 (dGPU)** | NVIDIA GeForce GTX 1050 (4GB) | ❌ macOS 不支持，已通过 `-wegnoegpu` 和 `SSDT-GPU-DISABLE` 屏蔽 |
| **内存 (RAM)** | 8 GB DDR4 2400MHz | ✅ |
| **硬盘 (Storage)** | SanDisk SD8SN8U128G1002 128GB SATA M.2 SSD | ✅ 已开启 `ThirdPartyDrives = True` 启用 TRIM（`NVMeFix 1.1.3` 保留兼容换装 NVMe 盘） |
| **有线网卡 (Ethernet)** | Realtek RTL8168/8111/8112 | ✅ `RealtekRTL8111 3.0.4` |
| **声卡 (Audio)** | Realtek ALC295 (ALC3254, `0x10ec0295`) | ⚠️ `AppleALC 1.9.8` + **`layout-id = 33`**：机身外放 ✅、内置麦克风 / Siri ✅、插拔切换正常；**板载 3.5mm 耳机孔直插三段式无麦设备有底噪电流声**（详见下方说明） |
| **无线网卡 (Wi-Fi)** | Intel Wi-Fi | ✅ `AirportItlwm 2.3.0`（Ventura 专用） |
| **蓝牙 (Bluetooth)** | Intel Bluetooth (`0x8087:0x0A2B`) | ✅ `BlueToolFixup 2.7.3 (FixA2DP)` + `IntelBluetoothFirmware 2.5.0` + `IntelBTPatcher 2.5.0` + `-btlfxa2dpcheck` + `UTBMap` 补全 `Port 4/5` 内建端口（注：无线互通相机 / 隔空投送因 Intel 网卡不支持 AWDL 属硬件限制，Photo Booth 无法无线调用 iPhone 摄像头；本机自带摄像头正常） |
| **内置键盘 / 快捷键** | ITE Device(8910) (`0x0B05:0x1869`) | ✅ 打字与 `Fn+F1~F3` 原生正常；其余热键通过附带的 **`Tools/ASUS_FX503VD_Hotkeys`** 免 kext 原生支持（见下表） |
| **触控板 (Trackpad)** | I2C HID Precision Touchpad | ✅ `VoodooI2C 2.9.1` + `VoodooI2CHID` |
| **读卡器 (Card Reader)** | Realtek Card Reader | ✅ `RealtekCardReader 0.9.8` + `RealtekCardReaderFriend 1.0.5` |
| **电池与传感器 / 亮度** | SMC & 背光控制 | ✅ `VirtualSMC 1.3.8` 套件 + `SMCLightSensor 1.3.8` + `BrightnessKeys 1.0.3` + `ECEnabler 1.0.6` |

---

## 🔊 声卡实测情况与已知限制（必读）

实测声卡芯片为 **`Realtek ALC295 / ALC3254` (`0x10ec0295`)**，内置扬声器引脚 `NID 0x14`、内置麦克风 `NID 0x12`、3.5mm 耳机孔 `NID 0x21`、耳麦检测 `NID 0x19`。

当前默认采用最稳妥的 **`layout-id = 33` (`21000000`)**：
- **正常**：机身外放声音正常、内置麦克风与 Siri 正常、插拔耳机可正常切换输出。
- **已知限制**：板载 3.5mm 耳机孔直插三段式无麦有源音响 / 耳机存在电流底噪。实测对比结果如下：
  - **`layout-id = 75`**（或向 `NID 0x20` 写入 Realtek `COEF 0x45 = 0xD689`）：可消除板载 3.5mm 底噪，但会强行进入 CTIA 四段耳麦模式并禁用 / 顶掉内置麦克风（且即使空口开机也会导致内置麦不可用）。
  - **`layout-id = 15`**：底层路径表缺少外放 / 耳机自动互斥切换逻辑，解锁 `NID 0x14` 后外放会常开且 3.5mm 变杂音。
  - **动态插拔切换 (`ALCPlugFix-Swift`)**：作为 root `LaunchDaemon` 运行时无法稳定监听桌面 CoreAudio 会话插拔事件。
- **推荐用法**：
  - 日常保持 **`layout-id = 33`**（不装 `ALCPlugFix`），机身外放 + 内置麦克风完美可用；外接 3.5mm 音响或 4 段带麦耳机建议使用 **蓝牙** 或免驱 **USB / Type-C 转 3.5mm 声卡小尾巴**（零电流声、完美支持四段耳麦）。
  - 如果你**完全不需要内置麦克风**、只用板载 3.5mm 耳机孔，可在 `config.plist` 中自行将 `layout-id` 改为 `75`（`4B000000`）。

---

## ⌨️ 原生 `Fn` 热键工具 (`Tools/ASUS_FX503VD_Hotkeys`)

经反编译实机原始 `DSDT.aml` 确认，ASUS FX503VD **没有 PS/2 键盘**（`PNP0303` / `PS2K` 均不存在），整块内置键盘挂在 USB 总线上，为 **`ITE Device(8910)` (`0x0B05:0x1869`)**，多数 `Fn` 功能键走华硕私有 HID 页 **`0xFF31`**（旧 `ROG-HID` DriverKit 扩展在 macOS Ventura 上因签名 / SIP 限制已失效）。

本仓库在 [`Tools/ASUS_FX503VD_Hotkeys`](Tools/ASUS_FX503VD_Hotkeys) 提供了**免 kext、免关闭 SIP** 的原生用户态守护程序 `FX503Hotkeys`：
1. 进入 macOS 后双击运行 **`install_hotkeys.command`**（若提示缺少 Command Line Tools，按弹窗安装完再重跑一次）。
2. 在 **系统设置 → 隐私与安全性** 的 **输入监控 (Input Monitoring)** 和 **辅助功能 (Accessibility)** 中添加并勾选 `~/Applications/FX503Hotkeys.app`，注销重登一次即可开机自启。
3. 如需查看按键原始键值可运行 `debug_hotkeys.command`；卸载运行 `uninstall_hotkeys.command`。

| 按键 | 状态与说明 |
| --- | --- |
| `Fn + F1 / F2 / F3` | ✅ 原生支持（静音 / 音量− / 音量+） |
| `Fn + F4` | ✅ 切换麦克风静音（带通知提示） |
| `Fn + F6` | ✅ 关闭显示器（`pmset displaysleepnow`） |
| `Fn + F7 / F8` | ✅ 原生屏幕亮度 − / +（配合平滑过渡效果更佳） |
| `Fn + F11` | ✅ 系统睡眠（`pmset sleepnow`） |
| `Fn + F12` | ✅ 切换 Wi-Fi 开关（飞行模式硬件 LED 为 Windows 驱动/EC 专属，不亮） |
| `Fn + ↑ / ↓` | ✅ 键盘背光亮度 0~3 级调节（唤醒自动恢复） |
| `Fn + Enter` | ✅ 打开「计算器」 |
| `Fn + F5`（性能档） | ⚠️ 华硕专属风扇/功耗曲线，macOS 无法安全直控 |
| `Fn + F9`（投影） | ⚠️ 固件通常发 `Win+P` 组合键，非 `0xFF31` 热键 |
| `Fn + F10`（触控板开关） | ⚠️ macOS 无公开 API 安全热开关 I2C 触控板 |
| `NumLock` | ⚠️ macOS 默认视作 `Clear` |

---

## ✅ 已解决的历史问题与关键修复记录

1. **第一启动项直接开机卡 `Ver: 1ATQ0310` / ASUS Logo**
   - **根因**：通过 OpenCore 1.0.8 DEBUG 日志定位，冷启动时 `ConsoleOutHandle` 无原生 GOP，导致 `OpenCanopy.efi` 在 `OCUI: Console attributes: 0` 处卡死。
   - **修复**：启用 `UEFI -> Output -> DirectGopRendering = True`、`UEFI -> AppleInput -> PointerPollMask = 0`、`PointerSupport = False`，将 `Misc -> Boot -> LauncherOption` 设为 `Short`，关闭 `AudioDxe.efi`（`SetupDelay = 0`）；同时将 **`Misc -> Boot -> PickerAttributes` 设为 `1`**，彻底隐藏 OpenCanopy 启动界面无法使用的鼠标指针（使用方向键 + 回车选择启动项）。
2. **屏幕亮度调节与平滑过渡**
   - 替换为 Acidanthera 官方 **1110 字节 `SSDT-PNLF.aml`**（`\_SB.PCI0.GFX0.PNLF`，含 Kaby Lake PWM 初始化）与官方 **`SSDT-ALS0.aml`**，移除 `AsusSMC.kext`，换回 **`SMCLightSensor.kext 1.3.8`** 并新增 **`BrightnessKeys.kext 1.0.3`**。
   - 在核显 `DeviceProperties` 中添加 **`enable-backlight-smoother = 01000000`** 开启平滑亮度过渡（滑块拉到最低关闭背光为 macOS 原生行为）。
3. **蓝牙稳定性与 AirPods A2DP 无声修复（macOS Ventura 13.4+）**
   - 替换为包含 Fast-Connect A2DP `HCI_Read_Clock` 补丁的 **`BlueToolFixup 2.7.3 (FixA2DP)`**，并在 `boot-args` 添加 **`-btlfxa2dpcheck`** 解决 AirPods Pro 等苹果耳机“已连接但无声音”问题。
   - 在 `NVRAM -> Add`（与 `Delete`）中注入 `bluetoothExternalDongleFailed = 00` 与 `bluetoothInternalControllerInfo`（14 字节 `00`），按官方建议调整驱动加载顺序为 **`BlueToolFixup` → `IntelBluetoothFirmware` → `IntelBTPatcher`**。
   - 在 `UTBMap.kext` 中补全实机 `HS07`（`Port 4`，`Internal 255`，Intel 8265 蓝牙 `0x8087:0x0A2B`）与 `HS08`（`Port 5`，`Internal 255`，内置摄像头）。
4. **SATA SSD TRIM 与自动亮度**
   - 开启 `Kernel -> Quirks -> ThirdPartyDrives = True`，为 SanDisk SATA M.2 SSD 启用 TRIM 支持；实测 `SMCLightSensor 1.3.8` + `SSDT-ALS0` 自动亮度与 `enable-backlight-smoother` 平滑过渡均工作正常。
5. **OpenCore 本体与驱动升级 & 顺序修复**
   - OpenCore 升级至 **1.0.8 RELEASE**，适配 `UEFI -> Drivers -> HideVerbose`。
   - 更新 `VirtualSMC` 套件 (`1.3.8`)、`WhateverGreen` (`1.7.1`)、`AppleALC` (`1.9.8`)、`BlueToolFixup` (`2.7.3 FixA2DP`)、`RealtekCardReader` (`0.9.8`)、`RealtekCardReaderFriend` (`1.0.5`)。
   - 修正 `VoodooI2C` 子插件（`VoodooGPIO` / `VoodooI2CServices` / `VoodooInput`）加载顺序，清理冗余 `#WARNING` 示例键。
6. **安装与恢复界面简体中文**
   - `NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82 -> prev-lang:kbd` 已设为 **`zh-Hans:252`**（并加入 `NVRAM -> Delete` 清除旧缓存）。

---

## 🛠️ 使用与维护须知

### 1. BIOS 与首次引导设置
- 在华硕 BIOS 中关闭 **`Fast Boot`**，将 **`Secure Boot`** 设为关闭 / `Other OS`。
- 首次将 EFI 写入本机硬盘 ESP 分区或 U 盘后，进入 OpenCore 菜单按 **`Space`** 显示辅助项，执行一次 **`Reset NVRAM`** 后重启。
- 若本机同时安装 Windows，请关闭 Windows 电源选项中的“快速启动”。

### 2. macOS 版本与 Wi-Fi 驱动说明
- 默认 SMBIOS 机型为 **`MacBookPro14,3`**，原生最高支持至 **macOS Ventura (13.x)**。
- Intel Wi-Fi 驱动 (`AirportItlwm.kext`) 与 macOS 主版本强绑定。如需切换系统版本（例如 Monterey 12.x 或通过 OCLP 升级 Sonoma 14.x+），请前往 [OpenIntelWireless/itlwm](https://github.com/OpenIntelWireless/itlwm) 下载对应版本替换。

### 3. USB 端口与个人三码提醒
- 如更换主板/外设后发现某些 USB 端口或蓝牙未识别，建议在 Windows 下用 [USBToolBox](https://github.com/USBToolBox/tool) 重新定制 `UTBMap.kext`。
- ✅ **已使用占位三码**：本仓库 `EFI/OC/config.plist` 中 `PlatformInfo -> Generic` 已使用官方标准占位三码（`W00000000001` / `M0000000000000001` / 全零 UUID / `112233445566` ROM）。下载使用前请务必用 GenSMBIOS / `macserial` 重新生成你自己的 `MacBookPro14,3` 三码。

---

## 🤝 鸣谢 (Credits)

* 🍎 [Apple](https://www.apple.com) 提供的卓越操作系统 macOS
* 🛠️ [Acidanthera](https://github.com/acidanthera) 团队维护的 OpenCore 及各类出色的核心 kexts
* 🙏 特别鸣谢 **[@agenzo](https://github.com/agenzo)** 大佬！感谢他帮忙解决了极其棘手的触控板驱动问题！
* 🌐 欢迎访问原作者博客：[xmdblog.com](https://www.xmdblog.com)
