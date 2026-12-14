#!/system/bin/sh
echo "=== HyperOS 长按电源键唤起 Gemini ==="
CUR=$(settings get global power_button_long_press 2>/dev/null)
echo "当前 power_button_long_press = $CUR"
settings put global power_button_long_press 5
NEW=$(settings get global power_button_long_press 2>/dev/null)
echo "已设置为 power_button_long_press = $NEW (5 = 数字助理)"
echo "长按触发时长 = $(settings get global power_button_long_press_duration_ms 2>/dev/null) ms"
echo "当前默认助理 = $(settings get secure assistant 2>/dev/null)"
