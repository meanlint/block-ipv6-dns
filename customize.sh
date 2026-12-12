#!/system/bin/sh

SKIPUNZIP=0

OLD_CONFIG="/data/adb/modules/block_ipv6_dns/config.sh"

ui_print "- 正在安装 Block IPv6 DNS 模块..."

if [ -f "${OLD_CONFIG}" ]; then
  ui_print "- 检测到旧版配置，自动保留现有 config.sh"
  cp -af "${OLD_CONFIG}" "${MODPATH}/config.sh"
  if ! grep -q '^BLOCK_FORWARD=' "${MODPATH}/config.sh" 2>/dev/null; then
    printf '\n# 是否同时拦截热点转发 (FORWARD 链)\nBLOCK_FORWARD="true"\n' >> "${MODPATH}/config.sh"
  fi
fi

ui_print "- 默认模式: 拦截非核心进程 (GID!=3005) 的 IPv6 53 端口 (OUTPUT + FORWARD)"
ui_print "- 如需调整参数，可编辑 /data/adb/modules/block_ipv6_dns/config.sh"
ui_print "- 重启后自动生效；也可在管理器中点击“操作”按钮免重启实时开关"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/rules.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
