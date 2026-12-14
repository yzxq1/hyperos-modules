# HyperOS Modules

适用于小米 HyperOS 3.0 (Android 16) 的两个独立修复模块，分别解决重启后长按电源键唤起 Gemini 失效，以及弹出软键盘时通知栏缺少一键切换输入法入口的问题。

## 模块列表

### 1. `hyperos-power-gemini`（KernelSU / Magisk 模块）

* **解决的问题**：在 HyperOS 3.0 中，即使通过原生「按住电源按钮」设置页面启用了长按电源键唤起 Google Gemini（`power_button_long_press = 5`），每次重启时系统 `PowerKeyRule.init()` 仍会调用 `MiuiShortcutTriggerHelper.setLongPressPowerBehavior()` 将其重置回 `1`（关机菜单）。
* **实现方式**：纯 Shell 模块（零常驻进程、零耗电）。在 `service.sh` 中等待 `sys.boot_completed=1` 与用户解锁后自动将 `global power_button_long_press` 恢复为 `5`，并提供 `action.sh` 支持在管理器中一键手动修复与状态检查。
* **安装方式**：在 KernelSU / Magisk 管理器中刷入 `hyperos-power-gemini-v1.0.zip` 并重启。

### 2. `hyperos-ime-switcher`（LSPosed / Xposed 模块）

* **解决的问题**：Android 16 / HyperOS 3.0 移除了旧版原生 Android 弹出软键盘时在通知栏显示「选择输入法」常驻通知的功能。
* **实现方式**：Hook `system_server` 中的 `InputMethodManagerService.updateSystemUiLocked(int, int, int)`：
  * 仅在软键盘弹出（`IME_VISIBLE`）时显示一条静默常驻通知「选择输入法」（显示当前输入法名称）；
  * 点击通知自动收起通知栏并调用系统原生 `showInputMethodPickerFromSystem()` 弹出输入法选择器；
  * 软键盘收起时立即取消通知；
  * 零额外进程、零轮询、零额外耗电。
* **安装方式**：安装 `hyperos-ime-switcher-v1.1.apk`，在 LSPosed 中启用模块（作用域勾选「系统框架」）并重启手机。

## 目录结构

```text
.
├── hyperos-power-gemini/     # KernelSU / Magisk 模块源码
└── hyperos-ime-switcher/     # LSPosed 模块源码与构建脚本
```
