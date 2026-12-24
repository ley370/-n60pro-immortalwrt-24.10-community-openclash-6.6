# Netcore N60 Pro 固件（社区版 · OpenClash）

基于 padavanonly ImmortalWrt 24.10-6.6 的 N60 Pro 有线主路由固件：代理为 OpenClash + Mihomo 双内核，带 MTK 硬件加速与闭源无线驱动。

## 固件概览

- 设备：Netcore N60 Pro（MT7986，512MB RAM / 128MB Flash）
- 底版：ImmortalWrt 24.10（padavanonly 社区源码），内核 6.6
- 包管理：opkg
- 镜像：sysupgrade.bin
- 定位：有线主路由，无线默认关闭（可手动开启）

## 插件与功能

### 代理

- **OpenClash**（钉版 0.48.022）：Mihomo 双内核钉版（Meta `alpha-gaf0c8cd` 为默认、Smart `alpha-smart-gdaf3ad0` 为离线备份，sha256 门禁），可离线切换；控制面板为 Metacubexd
- **更新策略**：内核/插件在线更新已删除（无版本更新页/检查更新入口/自动更新配置，更新脚本为桩、相关配置项迁移时删除），只走固件编译更新；GEO/Chnroute 分流数据保留自动更新。覆写设置 → Smart 设置页可离线切换 Meta/Smart 内核（固件双核，切换自动重启 OpenClash，失败自动回滚）。clash 内存守卫 v2.2 每 2 分钟采样检查，RSS 超 175MiB 重启 OpenClash（最多 3 次/小时），仅 MemAvailable 低于 60MiB 或重启配额耗尽才停 OpenClash 保整机，clash 缺席且 OpenClash 启用时自愈拉起；RSS 达 150MiB 或连接数 2 分钟激增 1000 条时自动快照归因（源 IP/目标端口 Top10）到 `/overlay/n60pro-guard/snapshots.log`，每周一 09:00 生成周报到同目录 `weekly.log`
- 预置脱敏配置模板（`/etc/openclash/config/`）：Fake-IP DNS、域名嗅探、私有段与国内直连、境外走代理、Tracker/PT 直连、高端口直连的分流规则，填入自有节点即可使用
- BT 绕过：防火墙层将高端口真实 IP 流量在进入 Mihomo 前放行直连（IPv4/IPv6），BT 下载不占用代理内核

### 去广告与 DNS

- **AdBlock-Fast**：默认启用，预置五条列表（StevenBlack、1Hosts-Lite、AdAway、anti-AD、Hagezi DoH 绕过），强制 DNS 53/853，开启 Mozilla/iCloud canary 域名，每周自动更新列表

### 网络

- **TurboACC-MTK**：HNAT/WARP 硬件加速
- **MT WiFi**：MTK 闭源无线驱动与配置界面
- **EQoS-MTK**：带宽限速（默认关）
- **WireGuard**、**DDNS**（默认关）、**UPnP**（默认关）、**banip** IP 黑名单（默认关）
- **udpxy + igmpproxy**：IPTV 组播转单播
- **WoL**：网络唤醒

### 系统与维护

- **nlbwmon** 流量统计、**statistics** 系统监控、**temp-status** CPU 温度
- **watchcat**：断网自动重启（预置国内 DNS 探测）
- **ttyd** 网页终端、**commands** 自定义命令、**package-manager** 软件包管理
- **p910nd**：USB 打印机共享

### 存储

- USB 存储与 ext4/vfat/exFAT/NTFS3/F2FS 文件系统、parted/e2fsprogs 分区工具，支持 U 盘 extroot 扩容 /overlay

## 默认配置

- LAN 192.168.10.1/24，DHCP 192.168.10.100–249，租期 7 天
- IPv6：WAN6 DHCPv6 前缀委派，LAN 以 RA + DHCPv6 分发 /64
- 无线默认关闭；时区 Asia/Shanghai，国内 NTP；Argon 主题，简体中文
- 每周日 03:00 自动重启
- zram 压缩交换 128MB；extroot 上存在 swapfile 时开机自动启用
- 内核调优：conntrack 上限 65536，UDP 超时 30/60 秒，TCP TIME_WAIT 30 秒，收发缓冲上限 10MB
- 日志归档到 extroot：系统与内核日志保留 30 天，OpenClash 日志保留 7 天（无 extroot 时不归档）
- 默认关闭：UPnP、banip、EQoS、DDNS（均已编入，按需开启）

## 使用说明

- 首次刷机请不保留设置，默认 LAN 等配置才会生效；保留设置升级会保留现有配置，以及 OpenClash 的节点、订阅与规则数据
- 代理节点：复制预置模板，填入自有节点后，在 LuCI → OpenClash → 配置文件管理上传并启用；不要直接运行模板（其中节点为占位符）
- 内核切换（全程离线，不联网下载）：默认 Meta；LuCI 覆写设置 → Smart 设置页按钮一键切换 Meta/Smart，自动重启 OpenClash、失败自动回滚
- U 盘扩容：U 盘第一分区格式化为 ext4 后，在 LuCI → 系统 → 自定义命令运行「U盘扩容 /overlay (extroot)」
- 自定义命令还预置了重启 OpenClash、重启网络、静态 IP 自检、路由统一查看

## 刷机注意

- sysupgrade.bin 可在 LuCI 系统升级或 U-Boot 恢复页刷入；恢复页刷入不保留设置
