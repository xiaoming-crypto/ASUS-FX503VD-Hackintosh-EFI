# ASUS FX503VD Hackintosh OpenCore EFI

[![macOS](https://img.shields.io/badge/macOS-Ventura%20(13.x)-lightgrey.svg)](https://www.apple.com/macos/ventura/)
[![OpenCore](https://img.shields.io/badge/OpenCore-1.0.8%20RELEASE-blue.svg)](https://github.com/acidanthera/OpenCorePkg)

本项目提供 **华硕 ASUS FX503VD** 笔记本电脑的 **OpenCore 1.0.8 (RELEASE)** 引导配置文件 (EFI)，已在 **macOS Ventura (13.7.x)** 下完成全面修复与实测验证。

## 💻 硬件配置与驱动状态 (Hardware Specifications)

| 组件 (Component) | 型号 / 驱动 (Model / Kexts) | 状态 (Status) |
| --- | --- | --- |
| **电脑型号 (Laptop)** | 华硕 ASUS FX503VD | ✅ (第一启动项直接冷启动 + 图形菜单正常) |
| **处理器 (CPU)** | Intel Core i7-7700HQ @ 2.80GHz | ✅ (`SSDT-PLUG` + `CpuTscSync 1.1.2`) |
| **核心显卡 (iGPU)** | Intel HD Graphics 630 | ✅ (QE/CI 加速、屏幕亮度滑块与快捷键正常；已配置核显 HDMI 2.0 补丁 `con2` HDMI + `enable-hdmi20` + `igfxonln=1`，未实测外接显示器；若个别批次物理 HDMI 接在独显 GTX 1050 上则需 USB DisplayLink) |
| **独立显卡 (dGPU)** | NVIDIA GeForce GTX 1050 (4GB) | ❌ (macOS 不支持，已通过 `-wegnoegpu` 和 `SSDT-GPU-DISABLE` 屏蔽) |
| **内存 (RAM)** | 8 GB DDR4 2400MHz | ✅ |
| **硬盘 (Storage)** | SanDisk SD8SN8U128G1002 128GB SSD | ✅ (`NVMeFix 1.1.3`) |
| **有线网卡 (Ethernet)** | Realtek RTL8168/8111/8112 | ✅ (`RealtekRTL8111 3.0.4`) |
| **声卡 (Audio)** | Realtek ALC295 (ALC3254, `0x10ec0295`) | ✅ (`AppleALC 1.9.8` + `layout-id = 75`，内置 COEF `0x45=0xD689` 耳机防底噪修复) |
| **无线网卡 (Wi-Fi)** | Intel Wi-Fi | ✅ (`AirportItlwm 2.3.0`，Ventura 专用) |
| **蓝牙 (Bluetooth)** | Intel Bluetooth | ✅ (`IntelBluetoothFirmware 2.5.0` + `IntelBTPatcher 2.5.0` + `BlueToolFixup 2.7.2` + Ventura NVRAM 键值) |
| **触控板 (Trackpad)** | I2C HID Precision Touchpad | ✅ (`VoodooI2C 2.9.1` + `VoodooI2CHID`) |
| **读卡器 (Card Reader)** | Realtek Card Reader | ✅ (`RealtekCardReader 0.9.8` + `RealtekCardReaderFriend 1.0.5`) |
| **电池与传感器 / 亮度键** | SMC & 亮度控制 | ✅ (`VirtualSMC 1.3.8` 套件 + `SMCLightSensor 1.3.8` + `BrightnessKeys 1.0.3` + `ECEnabler 1.0.6`) |

---

## ✅ 已解决的历史问题与关键修复记录

1. **第一启动项直接开机卡 `Ver: 1ATQ0310` / ASUS Logo**
   - **根因**：通过 OpenCore 1.0.8 DEBUG 日志定位，并非 BIOS 拒绝引导 OpenCore，而是冷启动时 `ConsoleOutHandle` 无原生 GOP，导致 `OpenCanopy.efi` 在 `OCUI: Console attributes: 0` 处卡死。
   - **修复**：启用 `UEFI -> Output -> DirectGopRendering = True`、`UEFI -> AppleInput -> PointerPollMask = 0`，将 `Misc -> Boot -> LauncherOption` 设为 `Short`，并关闭 `AudioDxe.efi`（`SetupDelay = 0`）以保持最快最稳的冷启动。现已可设为第一启动项直接冷启动并正常显示 `OpenCanopy` 图形菜单。
2. **屏幕亮度无法调节**
   - **根因**：原 `SSDT-PNLF.aml`（105 字节）缺少 `Scope (\_SB)` 被 macOS 忽略；原 `SSDT-ALS0.aml` 缺少对应重命名补丁无效；且 `AsusSMC.kext` 在缺少配套 DSDT 补丁时无法接管光感器。
   - **修复**：替换为 Acidanthera 官方 **1110 字节 `SSDT-PNLF.aml`**（`\_SB.PCI0.GFX0.PNLF`，含 Kaby Lake PWM 初始化）与官方 **`SSDT-ALS0.aml`**（`ACPI0008` / `smc-als`），移除 `AsusSMC.kext`，换回 **`SMCLightSensor.kext 1.3.8`** 并新增 **`BrightnessKeys.kext 1.0.3`**。
3. **声卡耳机底噪与双系统热重启预防**
   - **实测声卡**：`IOHDACodecVendorID = 0x10ec0295`（Realtek ALC295 / ALC3254），内置扬声器引脚为 `NID 0x14`。
   - **修复**：将 `layout-id` 调整为 **`75`** (`4b000000`)，保留 `NID 0x14` 外放正常的同时应用 Realtek `NID 0x20` COEF `0x45 = 0xD689` 硬件补丁消除耳机孔电流底噪。同时配置 `UEFI -> Audio -> ResetTrafficClass = True`、`AudioDxe.efi = False` 与 `boot-args` 中的 `alctsel=1 alcverbs=1`，预防未来安装 Windows 双系统后热重启切入 macOS 无声。
4. **蓝牙稳定性修复（macOS Ventura 13.4+）**
   - **修复**：在 `NVRAM -> Add`（与 `Delete`）中注入 `bluetoothExternalDongleFailed = 00` 与 `bluetoothInternalControllerInfo`（14 字节 `00`），修正蓝牙驱动加载顺序为 `IntelBluetoothFirmware` → `IntelBTPatcher` → `BlueToolFixup (2.7.2)`。
5. **OpenCore 本体与驱动升级 & 顺序修复**
   - OpenCore 升级至 **1.0.8 RELEASE**，并适配 `UEFI -> Drivers -> HideVerbose`。
   - 更新 `VirtualSMC` / `SMCBatteryManager` / `SMCProcessor` / `SMCSuperIO` (`1.3.8`)、`WhateverGreen` (`1.7.1`)、`AppleALC` (`1.9.8`)、`BlueToolFixup` (`2.7.2`)、`RealtekCardReader` (`0.9.8`)、`RealtekCardReaderFriend` (`1.0.5`)。
   - 修正 `VoodooI2C` 子插件（`VoodooGPIO` / `VoodooI2CServices` / `VoodooInput`）加载顺序，清理冗余 `#WARNING` 示例键。
6. **安装与恢复界面简体中文**
   - `NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82 -> prev-lang:kbd` 已从俄语 `ru-RU:252` 改为 **`zh-Hans:252`**（并加入 `NVRAM -> Delete` 清除旧缓存）。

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
