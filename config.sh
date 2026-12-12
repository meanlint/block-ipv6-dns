# 拦截范围:
#   all        = 拦截所有非核心进程的 IPv6 53 端口（默认，Wi-Fi 与 4G/5G 流量通用；需当前网络存在 IPv4 DNS）
#   link_local = 仅拦截发往 fe80::/10（路由器链路本地）的 IPv6 53 端口
MODE="all"

# 是否同时在 filter FORWARD 链拦截热点/共享网络下游设备的 IPv6 53 端口
# 不开热点时 FORWARD 链无数据包经过，零开销、零耗电
BLOCK_FORWARD="true"

# 放行的代理核心用户组 GID（boxproxy/box 等透明代理模块默认使用 root:net_admin，即 GID 3005；留空则不放行）
BYPASS_GID="3005"
