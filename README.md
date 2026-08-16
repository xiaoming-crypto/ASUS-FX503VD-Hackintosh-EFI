# ASUS FX503VD Hackintosh OpenCore EFI

[![macOS](https://img.shields.io/badge/macOS-Ventura-lightgrey.svg)](https://www.apple.com/macos/ventura/)
[![OpenCore](https://img.shields.io/badge/OpenCore-Supported-blue.svg)](https://github.com/acidanthera/OpenCorePkg)

本项目提供 **华硕 ASUS FX503VD** 笔记本电脑的 OpenCore 引导配置文件 (EFI)，目前主要在 macOS Ventura 系统下作为测试与使用。

## 💻 硬件配置 (Hardware Specifications)

| 组件 (Component) | 型号 (Model) | 状态 (Status) |
| --- | --- | --- |
| **电脑型号 (Laptop)** | 华硕 ASUS FX503VD | ✅ |
| **处理器 (CPU)** | Intel Core i7-7700HQ @ 2.80GHz | ✅ |
| **核心显卡 (iGPU)** | Intel HD Graphics 630 | ✅ (驱动正常，支持 QE/CI) |
| **独立显卡 (dGPU)** | NVIDIA GeForce GTX 1050 (4GB) | ❌ (macOS 不支持，已通过 `-wegnoegpu` 和 SSDT 屏蔽) |
| **内存 (RAM)** | 8 GB DDR4 2400MHz | ✅ |
| **硬盘 (Storage)** | SanDisk SD8SN8U128G1002 128GB SSD | ✅ |
| **有线网卡 (Ethernet)**| Realtek RTL8168/8111/8112 Gigabit Ethernet| ✅ |
| **声卡 (Audio)** | Realtek @ Intel High Definition Audio | ⚠️ (见下方已知问题) |
| **无线网卡 (Wi-Fi)** | Intel Wi-Fi | ✅ (通过 AirportItlwm 驱动) |

---

## ⚠️ 已知问题与妥协 (Known Issues & Workarounds)

> [!WARNING]
> **引导启动问题 (Critical Boot Issue)**
> 本机型如果将 OpenCore 设为默认第一启动项，将**无法正常开机**。
> **临时解决方案**：每次开机时必须**长按 `ESC` 键不放**，然后再按电源键，进入 BIOS 快捷启动菜单后，手动选择 OpenCore 进行引导。目前尝试过多种方案均无法从根本上修复此问题，请务必妥协使用此方式开机。

除了上述引导问题外，还有以下已知的小毛病：
1. **蓝牙 (Bluetooth)**：蓝牙功能大概率无法驱动或存在不稳定的情况。
2. **音频问题 (Audio Glitches)**：
   * 插入耳机时，耳机孔会有巨大的底噪电流声。
   * **双系统切换注意**：如果在 Windows 下直接选择“重启”进入 macOS 系统，macOS 下将会没有声音。**必须先将电脑彻底“关机”，然后再按电源键开机进入 macOS**，才能保证 macOS 的声卡正常工作。
   * 以上问题可更换 [VoodooHDA.kext](https://sourceforge.net/projects/voodoohda/) 解决，但音频质量可能有所下降。

---

## 🛠️ 安装与使用须知 (Pre-use Instructions)

在直接复制放入你的 EFI 分区之前，请务必阅读以下说明并完成相关配置：

### 1. macOS 版本与 Wi-Fi 驱动说明 (macOS Version & Wi-Fi Kext)
* **机型限制**：本 EFI 默认使用的 SMBIOS 机型为 `MacBookPro14,3`，该机型原生最高仅支持至 **macOS Ventura (13.x)**。
* **无线网卡驱动替换**：Intel Wi-Fi 驱动 (`AirportItlwm.kext`) 与 macOS 的系统版本是**强绑定**的。如果你打算安装/使用其他版本的系统（例如 Monterey 12.x，或者通过 OCLP 强上 Sonoma 14.x 等），**请务必前往 [OpenIntelWireless](https://github.com/OpenIntelWireless/itlwm) 官方仓库，下载与你目标 macOS 版本严格对应的 `AirportItlwm.kext` 并替换 EFI 中的原文件**。如果不替换，可能会导致内核崩溃 (Kernel Panic) 或 Wi-Fi 无法驱动。

### 2. 重新定制 USB 端口 (USB Mapping)
强烈建议在使用本 EFI 前，先在 Windows 系统下使用 [USBToolBox](https://github.com/USBToolBox/tool) 重新定制一下你本机的 USB 端口。定制完成后，将生成的 `UTBMap.kext` 替换掉当前 EFI 中的文件。这能最大程度保障你的睡眠唤醒正常以及外设的稳定。

### 3. 生成你自己的三码 (Generate SMBIOS)
为了保护账号安全并正常使用 Apple ID、iCloud 和 App Store 等服务，本 EFI 的 `config.plist` 中使用了空的三码信息。
请使用 [OpenCore Configurator](https://mackie100projects.altervista.org/opencore-configurator/) 或 GenSMBIOS：
* 打开 `config.plist`。
* 导航至 `PlatformInfo` -> `Generic`。
* 重新生成 `MLB`、`ROM`、`SystemSerialNumber` 和 `SystemUUID`。

---

## 🤝 鸣谢 (Credits)

* 🍎 [Apple](https://www.apple.com) 提供的卓越操作系统 macOS
* 🛠️ [Acidanthera](https://github.com/acidanthera) 团队维护的 OpenCore 及各类出色的核心 kexts
* 🙏 特别鸣谢 **[@agenzo](https://github.com/agenzo)** 大佬！感谢他帮忙解决了极其棘手的触控板驱动问题！
* 🌐 欢迎访问我的个人博客：[xmdblog.com](https://www.xmdblog.com) 获取更多技术分享与折腾日记。
