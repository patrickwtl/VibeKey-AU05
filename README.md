# Vibe Key AU05 · Mac 麦克风自动切换

**开机用 AU05，关机自动切回 Mac 内置麦克风。** 接收器不用拔，音频输出、Fn 口述和 Fn + Shift 翻译保持不变。

## 为什么做这个工具？

我经常在 Mac 内置麦克风和 AU05 之间切换，听写时反复遇到两个问题。

1. **话筒关了，Mac 还在用 AU05。** 因为 USB 接收器一直插着，系统可能仍把 AU05 作为默认输入，导致按下 Fn 听写时收不到声音。
2. **话筒开了，Mac 还在用内置麦克风。** 我对着手里的 AU05 说话，实际收音的却是 Mac。这样就失去了 AU05 近距离收音的优势，听写识别率也经常很低。

每次听写前都得检查输入设备，选错了还要手动切换、再说一遍。于是我做了这个工具，让 Mac 跟着话筒的开关自动切换麦克风。

## 工作原理与系统接口

**开关检测采用事件驱动。** 接收器主动上报事件，程序根据[事件类型、顺序和时间间隔](src/LinkEvents.h)判断话筒是开机还是关机。这样既省去持续轮询，也避免把单条消息或周期性上报误当成开关信号。

| macOS 接口（点击查看源码） | 何时调用 | 对你的影响 |
| --- | --- | --- |
| [IOKit · USB HID](src/VibeKeyAU05.c) | 启用后通过 `IOHIDDevice` 回调接收事件。接收器不可用时每 5 秒重试 | 只打开 [AU05 的独立厂商接口](src/Receiver.h)，不监听键盘或鼠标 |
| [Core Audio HAL](src/InputDevice.c) | 读写系统默认输入。切换后每 50 毫秒核对一次，最多 20 次 | 不改音频输出。若你选了其他麦克风，自动切换会保留该选择 |
| [AppKit · NSTimer](app/Main.m) | 管理窗口可见时，每 2 秒刷新当前输入 | 关窗后停止刷新，后台仍能响应话筒开关 |
| [launchd · launchctl](service.sh) | 查询、启停或卸载当前用户的后台服务 | 可仅本次运行，登录自启由你选择 |

**首次打开只读取状态。** 启用后，程序也只在本机运行，不录音、不联网、不保存原始 USB 报文。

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

独立社区工具 · [安装、卸载与源码构建](docs/GUIDE.md) · [MIT 许可证](LICENSE)
