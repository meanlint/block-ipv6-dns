# Block IPv6 DNS

一个极简的 Magisk / KernelSU / APatch 模块，通过 `ip6tables` 独立链拦截非代理核心进程的 IPv6 53 端口（UDP/TCP）出站与热点转发流量，防止 Android `netd` 在 IPv6 双栈环境下逃逸到系统/运营商 IPv6 DNS，从而解决 Root 透明代理（如 `boxproxy/box`、`box_for_root`、`sing-box`、`mihomo`）运行一段时间后 DNS 劫持失效、严重污染的问题。

## 适用场景

在 Android Root 透明代理环境（无 `VpnService`）下开启 IPv6 时（尤其是同时使用 IPv6 代理节点、Wi-Fi 与 4G/5G 流量）：

* 系统 `netd` 会同时拿到 IPv4 DNS 与 IPv6 DNS（如路由器 RDNSS 下发的 `fe80::` 链路本地 DNS，或运营商公网 IPv6 DNS）；
* `tun`、`tproxy`、`ebpf` 等透明代理模式往往难以完整拦住链路本地或部分 IPv6 DNS；
* 当被代理的 DNS 出现偶发抖动或超时，Android `netd` 会自动故障转移到响应更快的直连 IPv6 系统 DNS，导致代理核心收不到任何 53 端口请求、DNS 日志归零并大面积污染。

本模块强制阻断系统直接向 IPv6 53 端口发包，让 `netd` 毫秒级回落到 IPv4 DNS，由透明代理核心稳定接管。

## 特性

* **零后台常驻进程**：纯 `ip6tables` 规则，开机一次性加载，不耗电、无轮询。
* **不影响 IPv6 代理节点**：仅拦截目的端口 `53`，IPv6 代理节点通信不受影响。
* **自动覆盖热点共享**：默认在 `filter FORWARD` 挂载独立链 `NO_IPV6_DNS_FWD`；不开热点时无包经过（零开销），开热点时自动拦截下游设备的 IPv6 DNS 逃逸。
* **优先 `REJECT` 毫秒回落**：优先使用 `REJECT --reject-with icmp6-port-unreachable` 避免 `DROP` 带来的超时等待；若内核不支持 `ip6t_REJECT` 则自动回退 `DROP`，并在模块描述中显示当前生效动作。
* **安全放行**：`OUTPUT` 链自动放行本机回环 `::1/128`、系统 VPN/TUN 出口 `tun+` 以及透明代理核心用户组（默认 GID `3005` / `net_admin`）；`FORWARD` 链自动放行 `tun+`。
* **免重启实时开关**：支持 Magisk 28+ / KernelSU / APatch 管理器的 **“操作（Action）”** 按钮，一键暂停/启用并查看规则命中计数。
* **升级保留配置**：覆盖刷入新版时自动保留已修改的 `config.sh`。

## 安装与使用

1. 前往 [Releases](../../releases) 下载最新版本的 `block_ipv6_dns-*.zip`。
2. 在 Magisk / KernelSU / APatch 管理器中刷入并重启。
3. 重启后可在管理器模块描述中直接看到实时状态，例如：
   ```text
   ✅ 已启用（全部 IPv6:53 | OUTPUT+FORWARD | REJECT）| 点击“操作”可免重启切换
   ```
4. 点击模块右侧 **“操作”** 按钮即可免重启暂停/开启，并查看 `NO_IPV6_DNS` / `NO_IPV6_DNS_FWD` 的实时数据包命中计数。

## 配置项

配置文件位于 `/data/adb/modules/block_ipv6_dns/config.sh`（修改后点两次“操作”按钮即可热重载）：

```sh
# 拦截范围:
#   all        = 拦截所有非核心进程的 IPv6 53 端口（默认，Wi-Fi 与 4G/5G 流量通用；需当前网络存在 IPv4 DNS）
#   link_local = 仅拦截发往 fe80::/10（路由器链路本地）的 IPv6 53 端口
MODE="all"

# 是否同时在 filter FORWARD 链拦截热点/共享网络下游设备的 IPv6 53 端口
BLOCK_FORWARD="true"

# 放行的代理核心用户组 GID（boxproxy/box 默认使用 root:net_admin，即 GID 3005；留空则不放行）
BYPASS_GID="3005"
```

## 注意事项

* **纯 IPv6 单栈网络**：`MODE="all"` 依赖当前网络存在 IPv4 DNS（国内家用 Wi-Fi 与三大运营商 4G/5G 均为双栈）。若偶尔接入无 IPv4 DNS 的纯 IPv6 单栈网络，点一下管理器中的“操作”按钮即可立即暂停规则。
* **系统“私人 DNS”**：Android 系统的私人 DNS（DoT，TCP 853）不走 53 端口，建议在系统网络设置中关闭私人 DNS，交由代理核心统一处理。

## 本地打包

```sh
./build.sh
```

## License

[MIT](./LICENSE)
