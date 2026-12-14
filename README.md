# N60 Pro OpenClash 版 (Mihomo) — ImmortalWrt 24.10-6.6

磊科 N60 Pro 用的有线主路由固件：OpenClash + Mihomo 做代理，adblock-fast 做去广告。简洁、美观、稳定。不做 NAS。

## 一、适配设备

| 项目 | 说明 |
|---|---|
| 机型 | 磊科 N60 Pro（MT7986，512MB 内存 / 128MB 闪存） |
| 用途 | 有线主路由；无线默认关闭 |

不适用：拿 N60 当无线主路由、或要路由器做 NAS 文件共享的场景。

## 二、使用源码

| 项目 | 来源 |
|---|---|
| 底版 | padavanonly/immortalwrt-mt798x-6.6，分支 openwrt-24.10-6.6，上游 HEAD `c7b9308b29`（last-built-upstream-sha.txt 实记） |
| 内核 | 6.6.133 LTS |
| OpenClash | vernesong/OpenClash，dev 分支，0.48.020 |
| Mihomo 内核 | 双核预装：Meta（原版 INCLUDE_CORE 选项，编译时下载浮动最新）+ Smart（diy 注入离线备份 clash_smart） |
| temp-status | gSpotx2f/luci-app-temp-status（第三方，官方 feeds 无），0.7.1-r2 |
| 其余插件 | ImmortalWrt 官方 feeds |

构建：GitHub Actions（`.github/workflows/build.yml`），手动触发；每周日 03:00 自动比对上游 HEAD，有更新才编。配置 `n60-pro.config`，88 包。

## 三、默认配置

| 项目 | 默认值 |
|---|---|
| 网关（LAN） | 192.168.10.1，掩码 255.255.255.0 |
| DHCP | 192.168.10.100–249，租期 7 天 |
| 管理员 | root，无密码；首次进 LuCI 后立即在系统 > 管理权里设置 |
| SSH | root，无密码 |
| 无线 | 两个射频默认关闭（99 脚本遍历全部 wifi-device 节区关掉 + mtwifi 生成配置时即为禁用，双保险） |
| 界面 | LuCI，Argon 主题，简体中文，时区 Asia/Shanghai |
| NTP | 国内服务器：ntp1.aliyun.com、ntp.tencent.com、ntp.ntsc.ac.cn、time.apple.com |
| IPv6 | WAN6 DHCPv6 拿前缀委派（reqprefix auto），LAN RA + DHCPv6 分 /64 |
| 代理 | OpenClash + Mihomo 双核（Meta/Smart）已预装，节点须自己导入，策略组选 fallback |
| 去广告 | adblock-fast 已启用，只开 StevenBlack、1Hosts-Lite、AdAway 三条轻量列表（列表须联网下载，首次 WAN 未通时在 LuCI 里点刷新） |
| 通用优化 | watchcat ping 国内双目标（223.5.5.5 / 119.29.29.29，6h）；nlbwmon 缓冲与 sysctl rmem/wmem 上限 10485760；UDP conntrack 超时 30/60；BT 高位端口真实 IP 流在防火墙层 return 绕过 Mihomo（自定义防火墙脚本+watcher）；adblock-fast 下载超时 60/30、并行 4、每周四 05:04 自动更新 |
| 软件源 | 首次启动即注释掉 `/etc/opkg/distfeeds.conf` 里的 `immortalwrt_openclash` 行（该源无二进制包，`opkg update` 每次都会 404）；其余源不变，`opkg update` 不报错 |

以上默认只在不保留设置全新刷机后首次启动时生效一次，脚本跑完自删；勾“保留设置”刷机，旧网关与旧密码都会被恢复回来。

## 四、插件功能

| 功能 | 插件（版本） | 说明 |
|---|---|---|
| 代理 | OpenClash 0.48.020 + Mihomo 双核（Meta 日常 / Smart 备份） | 透明代理；策略组 fallback，只有节点不通才按顺序切换；国内直连、国外走代理 |
| 去广告 | adblock-fast 1.2.4-r4 | DNS 层拦截；预置启用，只开 StevenBlack、1Hosts-Lite、AdAway 三条轻量列表（约 7.8MB） |
| 硬件加速 | TurboACC-MTK + HNAT + WARP、BBR | MTK 闭源加速；HNAT 是否绕过代理须实机验证 |
| 限速 | eqos-mtk | 轻量 QoS |
| IPv6 | odhcp6c + odhcpd-ipv6only + luci-proto-ipv6 | WAN6 拿前缀委派，LAN 分 /64 |
| 远程访问 | WireGuard + DDNS | 外网访问只走 WireGuard，不做端口转发 |
| 端口转发 | UPnP（miniupnpd-nftables 2.3.9） | 默认不启用，用时手动开 |
| 唤醒 | WoL | 远程唤醒局域网设备 |
| 流量统计 | nlbwmon + statistics（collectd + rrdtool1） | 按设备流量、历史曲线 |
| 上网管控 | banip 1.5.6 | 封禁恶意 IP |
| IPTV | igmpproxy 0.4 + udpxy + luci-app-udpxy | 组播代理；udpxy 有 LuCI 界面（服务 → udpxy），igmpproxy 无界面，VLAN/接口按运营商手配 UCI |
| USB 存储 | USB2/3、ext4/vfat/exfat/NTFS3/F2FS、parted | 只做 /overlay 扩容，不做文件共享 |
| USB 打印 | p910nd 0.97 | 9100 端口共享，菜单在服务下 |
| 无线 | mt_wifi 7.6.6.1 + LuCI | 功能在，默认关闭 |
| 温度显示 | luci-app-temp-status 0.8.1-r1 | 状态页 CPU 温度 |
| 维护 | ttyd、自定义命令、cron 定时重启、watchcat、静态IP自检 | 见“五、便利性” |
| 界面 | Argon 2.4.3 + 全套中文包 | |

不在本版：PassWall2 / sing-box、AdGuardHome、vnstat2、SmartDNS / MosDNS、SQM、文件浏览器、硬盘休眠与磁盘管理（NAS 功能已删）。

## 五、刷机与刷后检查

刷机：产物只有 sysupgrade `.bin`，走 U-Boot 网页恢复页直刷，**不要勾“保留设置”**；刷后电脑改自动获取或固定 192.168.10.x，进 http://192.168.10.1/。

刷后 5 步：

1. 设管理员密码；确认无线两个射频均为禁用，服务菜单有 OpenClash 与 AdBlock-Fast。
2. OpenClash 导入节点（订阅须是 Clash 格式），策略组选 fallback 并设为默认；百度搜 IP 应为本地宽带 IP，Google 能打开。
3. 测广告是否被拦、国内域名解析是否正常；某站打不开时加白名单或直连规则。
4. 测 HNAT 是否绕过 OpenClash 与 adblock-fast。
5. IPv6：WAN6 拿到前缀委派，LAN 设备拿到 /64；IPTV 按运营商配好 VLAN/接口后测直播。

核对 99 脚本是否跑过：系统日志搜 `n60pro-defaults`，有记录即跑过。

便利性（已预置）：

- LuCI 系统内升级保留 OpenClash 四个数据子目录（节点、订阅、自定规则不丢），内核不保留、随固件更新；U-Boot 直刷不保留。
- 双内核切换：日常 Meta。离线切 Smart：`cp /etc/openclash/core/clash_smart /etc/openclash/core/clash_meta` 后在 LuCI 启用 Smart（插件靠 -v 含 smart 判型，不再联网下载）；切回 Meta：`rm /etc/openclash/core/clash_meta`（删 overlay 副本露出固件内 Meta）后关闭 Smart。
- LuCI 自定义命令三条：U盘扩容 /overlay（extroot，`/usr/bin/n60pro-extroot.sh`）、重启 OpenClash（`/etc/init.d/openclash restart`）、重启网络（`/etc/init.d/network restart`）。
- 每周日 03:00 自动重启（LuCI 系统 > 定时重启可关）。

注意：节点与订阅（含账号）不能进固件；IPTV 的 VLAN 须刷后按运营商实际配。

## 六、变更历史

| 日期 | 版本 | 变更 |
|---|---|---|
| 2026-12-11 | v3 | 99 脚本加 swap 自启（/overlay/swapfile 存在时首次启动 swapon 并写 rc.local 持久化；随下次编译生效） |
| 2026-12-11 | v3 待编 | 删 luci-app-attendedsysupgrade（88→87 包；ASU 只编官方原版，误点会刷掉定制，定制更新只走 GitHub 编译） |
| 2026-12-11 | v3 | DHCP 租期 30 天改 7 天（用户定；99 脚本 + README 同步；随下次编译生效） |
| 2026-12-10 | v3 文档修正 | README 删 AP 行与隐私内容（宽带套餐、ISP 情况、NAS），只留固件相关内容 |
| 2026-12-10 | v3 文档修正 | README 修正：luci-app-udpxy 已编进固件（服务 → udpxy，中文包齐全），temp-status 版本改为 0.8.1-r1（以 run #4 manifest 为准） |
| 2026-12-09 | v3 补丁（未编） | 99 脚本加注释 openclash 坏源一行（`opkg update` 404 根因，2026-12-09 23:36 实机验证）；run #6 不含此修法，随下次编译生效 |
| 2026-12-09 | v3 补丁2（未编） | diy-part2 补 luci-app-adblock-fast overview.js handleSaveApply（保存前先抓 schedule 再 apply，修 LuCI 报“Failed to update cron schedule.”；论坛补丁思路、作者自述未必完整，故只做最小改动，锚点校验+build.yml 门禁双验）；run #6 不含，随 run #7 生效，刷后须实测 LuCI 每周更新保存 |
| 2026-12-09 | v3 | 方案 A 定稿：OpenClash 0.47.156 + Mihomo v1.19.34 编译时注入；补 temp-status；一键 extroot；便利性三项；清 2 行死配置；DHCP 租期改 30 天（下次编译生效）；88 包 |
| 2026-12-09 | v2 | 换 adblock-fast，删 vnstat2；93→90 包；未编。预装内核做法有误（INCLUDE_CORE 选项不存在，实际未预装），v3 已改注入 |
| 2026-12-09 | v1 | 基于 #10 只换代理：PassWall2 + sing-box → OpenClash + Mihomo；92→93 包；未编 |
| 2026-12-08 | #10 | 修 99 脚本嵌套问题（`cp -a` 合并 + 位置门禁）；92 包；已编成，可刷 |
| 2026-12-08 | #9 | 99 脚本加固；但脚本在镜像里放错位置，LAN 不会变 10.1，别刷（已删） |
| 2026-12-07 | #8 | LAN 6.1 改 10.1；加 IPv6；删 NAS 功能（硬盘休眠、磁盘管理），p910nd 保留；92 包 |
| 2026-11-19 | #7 | 94 包；无线默认关双保险 |
| 2026-11-18 | #5/#6 | 标准版首次编成；97 包；NAS 菜单并入服务 |

文件说明：

- `.github/workflows/build.yml`：构建工作流（手动触发 + 每周日 03:00 查上游）
- `n60-pro.config`：编译配置（目标机型 + 88 包清单）
- `diy-part1.sh`：第三方源（OpenClash、temp-status）
- `diy-part2.sh`：编译后处理（Rust 修复、mtwifi 默认禁用无线、p910nd 菜单移到服务、注入 Smart 备份内核；Meta 走原版 INCLUDE_CORE 选项）
- `files/`：首次启动设置（99 脚本）与 extroot 脚本、升级保留清单
| 2026-12-12 | v3 待编 | 通用优化进固件：BT 防冲垮三层（防火墙 return 绕过脚本+watcher、tracker geosite fake-ip-filter、UDP conntrack 超时 30/60）、sysctl rmem/wmem 上限 + nlbwmon 缓冲 10485760、watchcat 改国内双目标、adblock-fast 超时 60/30 并行 4 + 每周四 05:04 更新、OpenClash 模板升 v4 脱敏版；build.yml 加门禁与隐私扫描；均已实机验收，随下次编译生效 |
| 2026-12-12 | 待编 | 日志三套保留：OpenClash log_size 16384 + 4MB 轮转归档（14 天/2GB 上限）、系统日志环形 512KB + 落盘轮转（30 天）、内核 dmesg 增量归档（30 天/512MB 上限）；归档均带 extroot 守卫，未扩容不写内置闪存；实机验收，随下次编译生效 |
| 2026-12-13 | 待编 | CI/脚本优化：OpenClash 版本门禁降警告+记录实际版本、make 回退简化、bt-bypass 按链计数、extroot 改 UUID 挂载、WARP debug 两项关闭（待编译验证）；Rust ci-llvm=false 保留 |
| 2026-12-13 | 待编 | OpenClash 模板健康检查放宽：url-test interval 60→300、fallback 60→120；log-level 保持 info（连接日志供验收排障，轮转兜底） |
| 2026-12-13 | 待编 | sysupgrade.conf 收窄为 OpenClash 四个数据子目录（防内核遮蔽）、模板显式 fake-ip-range6 + nameserver-policy + 微软连通性域名、日志容量口径分开、bt 锁龄检查、文档漂移修正 |
| 2026-12-13 | 待编 | 双内核编入：Meta 改走上游原版 INCLUDE_CORE 选项（浮动最新，不再 diy 钉版 v1.19.34 注入），Smart 内核 diy 注入为离线备份 clash_smart（约 +13MB，固件约 56MB）；build 门禁验双核在位 |
| 2026-12-13 | 待编 | 护 U 盘：zram-swap 128MB（优先级 100，先于 U 盘 swapfile）+ 日志归档往日文件 gzip 压缩 |
| 2026-12-13 | 待编 | sysctl 护栏：conntrack_max=65536、tcp time_wait=30、swappiness=10 |
| 2026-12-13 | 待编 | OpenClash 日志轮转阈值 4MB→1MB、保留尾部 2000→1000 行（LuCI 日志页读不动大文件，日常保持可显示） |

## 2026-12-13 编译层批次

- 删除 arpbind、autoreboot（改 cron 周日 03:00，sleep 70 防无 RTC 循环）、ntfs3/f2fs/f2fs-tools。
- luci-app-package-manager 为上游默认包集/luci 集合强制依赖，接受编入；删 GUI 决定因上游强制依赖无法落地。
- kmod-fs-ntfs3/kmod-fs-f2fs/f2fs-tools 为上游依赖强制拉回，接受编入；USB 保守瘦身后续再处理。
- 新增 collectd-mod-conntrack；UPnP/eqos/banip/DDNS 保留编入、出厂默认关。
- 99 脚本防覆盖守卫（初始化标记）、孤儿配置守卫清理、静态 IP 自检 `/usr/sbin/lan-ip-audit.sh` + 自定义命令。
- 工作流门禁：defconfig 死行报告、禁入插件硬拦、镜像体积警告/硬拦。

## 2026-12-14 批次（8 项，用户批准）

- extroot fstab 自愈（99 迁移块：merged fstab 始终含 /overlay 条目；sda1 有旧 upper 但未挂载时补条目重启一次，标记防循环）。
- 内核默认 Smart：固件 clash_meta=Smart、clash_smart=Smart、clash_meta_meta=Meta（切回 Meta：cp clash_meta_meta clash_meta 并关 Smart）；迁移块按 smart_enable 自动匹配防 crash loop。
- 99 脚本版本化文件名 99-n60pro-defaults-20261214（防 extroot whiteout 遮蔽，每批 bump 日期）。
- sysctl 护栏移 /etc/sysctl.d/99-n60pro.conf（不进保留清单，固件版恒生效；sysctl.conf 同值防旧副本反盖）。
- 面板只留 Metacubexd，删 Zashboard UI 与按钮（用户拍板，省约 4.34 MiB）。
- extroot 脚本安全化：只归档 upper/work 到 upper-old-<时间>，保留 swapfile/openclash-logs/system-logs，不再清整盘。
- adblock-fast 五列表进 factory 模板（StevenBlack/1Hosts-Lite/AdAway/anti-AD/Hagezi-DoH-Bypass，canary 开，强制 DNS 53+853，每周四 05:04，超时 60/30 并行 4）。
- 新增只读 /usr/sbin/route-audit.sh 路由统一查看 + LuCI 自定义命令。

## 刷机前检查清单（2026-12-14 run #22 事故后新增）

保留设置刷机时 sysupgrade 先把配置备份打包进 tmpfs，备份包 + 固件包必须小于 tmp 空闲，否则静默失败（卡在 Saving config files、不重启）。刷前 SSH 查：

```sh
df -h /tmp; du -sh /overlay/upper/etc/openclash/* 2>/dev/null | sort -h | tail -5
```

- upper 里不要留内核备份（meta-backup 等大文件），固件迁移块会自动清理已知残留（zashboard、meta-backup），但新产生的大文件靠刷前自查。
- tmp 空闲不足时先删 /tmp 残留文件（如旧 sysupgrade.tgz），或停 OpenClash 腾内存。
- LuCI 刷写无反应且未重启时，查 `logread | grep upgrade` 是否停在 Saving config files；清理后可用 SSH `sysupgrade -v /tmp/firmware.bin` 带日志重刷。
- 刷后验收：extroot 挂载、内核版本、enable/config_path、面板、插件日志页、route-audit、bt-bypass 规则计数。
- 刷后查内部 overlay（/mnt/ubi0_2）占用：配置备份先恢复进内部 overlay 再挂 extroot，sysupgrade.tgz 与 Geo/core 副本会残留写满内部 overlay（run #22 实测 99%），迁移块已自动清理，仍建议刷后 `df -h /mnt/ubi0_2` 确认。
