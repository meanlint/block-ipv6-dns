#!/system/bin/sh

MODDIR="${0%/*}"
[ -f "${MODDIR}/config.sh" ] && . "${MODDIR}/config.sh"

MODE="${MODE:-all}"
BLOCK_FORWARD="${BLOCK_FORWARD:-true}"
BYPASS_GID="${BYPASS_GID:-3005}"
CHAIN_OUT="NO_IPV6_DNS"
CHAIN_FWD="NO_IPV6_DNS_FWD"
PROPFILE="${MODDIR}/module.prop"

if ip6tables -w 100 -L >/dev/null 2>&1; then
  IP6="ip6tables -w 100"
else
  IP6="ip6tables"
fi

is_out_enabled() {
  $IP6 -t filter -C OUTPUT -j "${CHAIN_OUT}" >/dev/null 2>&1
}

is_fwd_enabled() {
  $IP6 -t filter -C FORWARD -j "${CHAIN_FWD}" >/dev/null 2>&1
}

is_enabled() {
  is_out_enabled || is_fwd_enabled
}

update_desc() {
  local status_text="$1"
  [ -f "${PROPFILE}" ] || return 0
  sed -i "s#^description=.*#description=${status_text}#" "${PROPFILE}" 2>/dev/null || true
}

ACTION_USED="REJECT"
add_block_rule() {
  local chain="$1"
  shift
  if $IP6 -t filter -A "${chain}" "$@" -j REJECT --reject-with icmp6-port-unreachable >/dev/null 2>&1; then
    return 0
  fi
  ACTION_USED="DROP"
  $IP6 -t filter -A "${chain}" "$@" -j DROP >/dev/null 2>&1
}

cleanup_chain() {
  local parent="$1"
  local chain="$2"
  while $IP6 -t filter -C "${parent}" -j "${chain}" >/dev/null 2>&1; do
    $IP6 -t filter -D "${parent}" -j "${chain}" >/dev/null 2>&1 || break
  done
  $IP6 -t filter -F "${chain}" >/dev/null 2>&1 || true
  $IP6 -t filter -X "${chain}" >/dev/null 2>&1 || true
}

enable_rules() {
  local mode_label scope_label

  ACTION_USED="REJECT"

  # 1. 配置本机出站链 (filter OUTPUT)
  $IP6 -t filter -N "${CHAIN_OUT}" >/dev/null 2>&1 || true
  $IP6 -t filter -F "${CHAIN_OUT}" >/dev/null 2>&1 || true

  # 放行本机回环地址与系统 VPN / TUN 出口
  $IP6 -t filter -A "${CHAIN_OUT}" -d ::1/128 -j RETURN >/dev/null 2>&1 || true
  $IP6 -t filter -A "${CHAIN_OUT}" -o tun+ -j RETURN >/dev/null 2>&1 || true

  # 放行透明代理核心进程组
  if [ -n "${BYPASS_GID}" ]; then
    $IP6 -t filter -A "${CHAIN_OUT}" -m owner --gid-owner "${BYPASS_GID}" -j RETURN >/dev/null 2>&1 || true
  fi

  if [ "${MODE}" = "link_local" ]; then
    add_block_rule "${CHAIN_OUT}" -d fe80::/10 -p udp --dport 53
    add_block_rule "${CHAIN_OUT}" -d fe80::/10 -p tcp --dport 53
    mode_label="仅 fe80::/10"
  else
    add_block_rule "${CHAIN_OUT}" -p udp --dport 53
    add_block_rule "${CHAIN_OUT}" -p tcp --dport 53
    mode_label="全部 IPv6:53"
  fi

  if ! is_out_enabled; then
    $IP6 -t filter -I OUTPUT 1 -j "${CHAIN_OUT}" >/dev/null 2>&1 || return 1
  fi

  # 2. 配置热点/共享转发链 (filter FORWARD，不支持 -m owner)
  if [ "${BLOCK_FORWARD}" = "true" ]; then
    $IP6 -t filter -N "${CHAIN_FWD}" >/dev/null 2>&1 || true
    $IP6 -t filter -F "${CHAIN_FWD}" >/dev/null 2>&1 || true

    $IP6 -t filter -A "${CHAIN_FWD}" -i tun+ -j RETURN >/dev/null 2>&1 || true
    $IP6 -t filter -A "${CHAIN_FWD}" -o tun+ -j RETURN >/dev/null 2>&1 || true

    if [ "${MODE}" = "link_local" ]; then
      add_block_rule "${CHAIN_FWD}" -d fe80::/10 -p udp --dport 53
      add_block_rule "${CHAIN_FWD}" -d fe80::/10 -p tcp --dport 53
    else
      add_block_rule "${CHAIN_FWD}" -p udp --dport 53
      add_block_rule "${CHAIN_FWD}" -p tcp --dport 53
    fi

    if ! is_fwd_enabled; then
      $IP6 -t filter -I FORWARD 1 -j "${CHAIN_FWD}" >/dev/null 2>&1 || true
    fi
    scope_label="OUTPUT+FORWARD"
  else
    cleanup_chain FORWARD "${CHAIN_FWD}"
    scope_label="OUTPUT"
  fi

  update_desc "✅ 已启用（${mode_label} | ${scope_label} | ${ACTION_USED}）| 点击“操作”可免重启切换"
  return 0
}

disable_rules() {
  cleanup_chain OUTPUT "${CHAIN_OUT}"
  cleanup_chain FORWARD "${CHAIN_FWD}"

  update_desc "⏸️ 已暂停 | IPv6 53 端口拦截未启用，点击“操作”可免重启重新开启"
  return 0
}

print_counters() {
  if is_out_enabled; then
    echo "--- OUTPUT (${CHAIN_OUT}) ---"
    $IP6 -t filter -L "${CHAIN_OUT}" -v -n 2>/dev/null
  fi
  if is_fwd_enabled; then
    echo "--- FORWARD (${CHAIN_FWD}) ---"
    $IP6 -t filter -L "${CHAIN_FWD}" -v -n 2>/dev/null
  fi
}

show_status() {
  if is_enabled; then
    echo "状态: 已启用 (MODE=${MODE}, BLOCK_FORWARD=${BLOCK_FORWARD}, BYPASS_GID=${BYPASS_GID})"
    print_counters
  else
    echo "状态: 已暂停"
  fi
}

case "$1" in
  enable)
    enable_rules
    ;;
  disable)
    disable_rules
    ;;
  toggle)
    if is_enabled; then
      echo "切换前命中统计:"
      print_counters
      disable_rules
      echo ""
      echo ">>> 已暂停 IPv6 DNS 拦截规则"
    else
      if enable_rules; then
        echo ">>> 已启用 IPv6 DNS 拦截规则 (MODE=${MODE}, BLOCK_FORWARD=${BLOCK_FORWARD}, ACTION=${ACTION_USED})"
        print_counters
      else
        echo ">>> 启用失败：无法写入 ip6tables 规则"
        exit 1
      fi
    fi
    ;;
  status)
    show_status
    ;;
  *)
    echo "用法: $0 {enable|disable|toggle|status}"
    exit 1
    ;;
esac
