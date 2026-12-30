# Vibe Key AU05 · Mac 麦克风自动切换

**开机用 AU05，关机自动切回 Mac 内置麦克风。** 接收器不用拔，音频输出、Fn 口述和 Fn + Shift 翻译保持不变。

## 为什么做这个工具？

话筒关机后，插在 Mac 上的 USB 接收器仍然在线，macOS 可能继续把 AU05 作为默认输入。下次按 Fn 听写或开会时，应用就可能收不到声音。这个工具省去了每次手动切换麦克风的麻烦。

## 它是怎么工作的？

开关检测采用**事件驱动**，无需轮询话筒状态。接收器通过独立的 USB HID 接口主动上报事件。程序根据[事件的类型、顺序和时间间隔](src/LinkEvents.h)识别开机或关机，再通过 [Core Audio](src/InputDevice.c) 切换默认输入。

如果接收器不可用，后台每 5 秒尝试重连。若你手动选择了第三只麦克风，程序会保留你的选择。

## 适用硬件

<p align="center">
  <img src="https://docs.ulanzistudio.com/assets/au05-01.CSS5wgOl.png" width="10%" alt="优篮子 Vibe Key AU05 月光银正面">
  <img src="https://www.ulanzi.com/cdn/shop/files/au05-dualmode-dongle-v2-20261227.jpg?v=1798421704&amp;width=800" width="37%" alt="AU05 通过 USB-C 接收器连接电脑，旋钮灯常亮表示已连接">
  <img src="docs/preview.png" width="41%" alt="Vibe Key 管理窗口，可手动切换输入或设置登录自启">
</p>

优篮子（Ulanzi）**Vibe Key（AU05）** 集麦克风、3 个按键和 1 个旋钮于一体。本工具仅支持 **2.4 GHz USB-C 接收器模式**（输入名 `AU05`），不支持蓝牙。

[京东自营购买](https://item.jd.com/100409579980.html) · [Ulanzi 官方商城](https://www.ulanzi.com/products/au05-vibe-key-ai-voice-input-keypad-i018) · [官方中文指南](https://docs.ulanzistudio.com/vibekey/au05/?lang=zh)　｜　产品图来自 Ulanzi

## 快速开始

1. [下载 macOS 版](https://github.com/patrickwtl/VibeKey-AU05/releases/latest)，解压后将 **Vibe Key.app** 拖到「应用程序」。
2. 插入接收器，打开应用，选「仅本次运行」。开关一次话筒，确认系统输入随之切换。
3. 验证成功后点「开启登录自启」。若休眠时错过开关事件，重新开关一次即可。

macOS 13+ · Apple 芯片已实测，Intel 未实测 · 应用未经 Apple 公证

独立社区工具，不录音、不联网。[安装、卸载与源码构建](docs/GUIDE.md) · [MIT 许可证](LICENSE)
