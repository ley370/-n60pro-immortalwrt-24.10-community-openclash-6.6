# N60 Pro OpenClash 版 (Mihomo) — ImmortalWrt 24.10-6.6

基于 padavanonly/immortalwrt-mt798x-6.6（分支 openwrt-24.10-6.6）的定制固件，面向磊科 N60 Pro（512MB 内存 / 128MB 闪存），有线主路由用途，无线默认关闭。

本版是标准版 #10 的 OpenClash 变体：只换代理（PassWall2 + sing-box 换成 OpenClash + Mihomo），其余与 #10 完全一致。与 PassWall2 版不能共存——两者都会接管透明代理/DNS，同时装会互相抢规则；刷本版前须停用/删掉 PassWall2 版固件，节点须在 OpenClash 里重建。

## 一、固件配置

### 底版

- ImmortalWrt 24.10，内核 6.6 LTS，包管理 opkg
- MTK 闭源加速栈：HNAT + WARP + TurboACC-MTK（WARP_CHIPSET=mt7986）
- 闭源 mt_wifi 驱动（已装，默认关闭）

### 默认设置

- LAN：192.168.10.1/24，DHCP 默认（客户端 192.168.10.100–249）
- 无线：默认关闭（两个射频均 disabled；开无线在 LuCI 里启用并设 SSID/密码）
- root：无密码，首次进 LuCI 后立即设置
- 时区：Asia/Shanghai（CST-8），NTP 为国内服务器
- LuCI：Argon 主题，简体中文

### 文件说明

- `.github/workflows/build.yml`：GitHub Actions 工作流（手动触发 + 每周日 03:00 定时检查上游：比对 padavanonly 分支 HEAD 与库内 `last-built-upstream-sha.txt`，有更新才编，无更新跳过；手动触发永远编；编成后自动把本次上游 sha 写回该文件；产物名带 `-OpenClash`，ccache key 带 `openclash`，与 PassWall2 版缓存隔离）
- `n60-pro.config`：编译配置（目标机型 + 软件包清单，90 个包，SHA256 前 16 位 `3865f8a5a9a4f560`）
- `diy-part1.sh`：第三方源（openclash，vernesong/OpenClash，dev 分支；v2 已删 AdGuardHome LuCI clone，adblock-fast 在官方 feeds 里，不用 clone）
- `diy-part2.sh`：编译后处理（Rust 编译修复；NAS 菜单分项移动（有哪项移哪项，p910nd 移到服务）；mtwifi 生成默认禁用无线）
- `files/etc/uci-defaults/99-n60pro-defaults`：首次启动设置（LAN 10.1、关无线、Argon、中文、时区、IPv6；v2 新增 adblock-fast 启用 + 三条轻量规则源；v3 新增在 LuCI 自定义命令里预置“U盘扩容 /overlay (extroot)”）
- `files/usr/bin/n60pro-extroot.sh`（v3 新增）：一键 extroot 脚本，见“四、v3”一节

## 二、功能效果

| 功能 | 插件与效果 |
|---|---|
| 代理 | OpenClash + Mihomo（Meta 内核 v1.19.34，编译时注入；策略组 fallback，按顺序故障切换）；节点与规则在 LuCI 服务 > OpenClash 里配 |
| 去广告 | adblock-fast + LuCI（v1.2.4-r4，官方 feeds，99 脚本预置启用 + StevenBlack、1Hosts-Lite、AdAway 三条轻量列表） |
| 远程访问 | WireGuard（luci-proto-wireguard + wireguard-tools） |
| 动态域名 | DDNS |
| 限速 | eqos-mtk |
| 流量统计 | nlbwmon（按设备）、statistics（历史曲线）；vnstat2 已删（接口总量与 statistics 曲线重复） |
| 上网管控 | banip |
| IPTV | igmpproxy + udpxy（组播代理 + 单播转发，中国大陆 IPTV 用；VLAN/接口刷后按运营商配） |
| IPv6 | odhcp6c（WAN6 DHCPv6 拿前缀委派）+ odhcpd-ipv6only（LAN RA + DHCPv6 分 /64）+ luci-proto-ipv6；防火墙默认拦入站 |
| 端口转发 | UPnP（miniupnpd） |
| 唤醒 | WoL |
| 硬件加速 | TurboACC-MTK + HNAT + WARP、BBR |
| 无线 | mt_wifi + LuCI；默认关闭 |
| USB 存储 | USB2/3、ext4/vfat/exfat/NTFS3/F2FS、parted、e2fsprogs；只做 /overlay 扩容，不做文件共享 |
| USB 打印机 | p910nd（kmod-usb-printer），9100 端口共享（用户定保留） |
| 中国大陆优化 | OpenClash 自带 DNS 分流（fake-ip / redir-host）、国内 NTP、时区 Asia/Shanghai、简体中文、igmpproxy + udpxy（IPTV 组播） |
| 网页终端 | ttyd |
| 自定义命令 | luci-app-commands |
| 定时重启 | luci-app-autoreboot（默认不启用） |
| 断网自愈 | watchcat |
| 固定 IP | arpbind |
| 升级 | attendedsysupgrade、opkg 界面 |

效果说明：

- 定位：家庭网络中枢、上网管理控制中枢；不做 NAS 相关功能（硬盘休眠、磁盘管理已删，顶级 NAS 菜单随之消失；打印机共享用户定保留，菜单移到服务下）。
- 简洁稳定：一功能只留一个实现（去广告只留 adblock-fast、代理只留 OpenClash/Mihomo、QoS 只留 eqos-mtk、DNS 分流只留 OpenClash），不加实验性插件；90 包。
- 去广告只留 adblock-fast（DNS 层拦截，给 dnsmasq 供拦截列表；无独立大二进制、无统计界面、无 DoH/DoT——效果见下）。
- 去广告效果 / 负载（与 AdGuardHome 比，按实测口径，不夸大）：核心拦截效果接近，都是 DNS 层、同一类列表，日常浏览广告横幅/弹窗/追踪大都拦得住，视频贴片广告都拦不住；差距约 5–10%，主要在 AdGuardHome 的自定义规则、按客户端统计、查询日志、DoH 上游这些附加功能上。负载上 adblock-fast 更低：AdGuardHome 是独立服务（CPU 约 1–3%，常驻几十 MB 内存，另占 53/3000 端口）；adblock-fast 本质是 dnsmasq 在做拦截，几乎不额外占资源，规则文件约 7.8MB（只开三条轻量列表时），内存随 dnsmasq 走。
- OpenClash 代理策略：策略组用 fallback（用户定 2026-11-18：只有不通才按顺序切换，节点可用时不自动切，不持续比延迟）；不要用 url-test 持续比延迟（会频繁切换）。国内直连、国外走代理，分流规则在 OpenClash 配置里配（规则集由 OpenClash 在线更新）。
- Mihomo 内核已随固件预装（v2 新增）：编译时从上游下载 Meta 内核（arm64）装进 `/etc/openclash/core/clash_meta`，刷后不用再点“版本更新”下内核，直接导入节点就能用。内核版本跟上游 core/master 浮动、不钉版本；若编译机访问 GitHub 失败，编译会在该步报错、不出坏固件。
- 节点故障自动切换：策略组用 fallback（用户定 2026-11-18：只有不通才按顺序切换，节点可用时不自动切，不持续比延迟）。不要用 url-test 持续比延迟（会频繁切换出口 IP/地区）。可直接用的默认配置示例（节点名须与代理列表里的名字逐字一致）：

```yaml
proxy-groups:
  - name: "主用"
    type: fallback
    proxies:
      - "节点A"
      - "节点B"
      - "节点C"
    url: "https://www.gstatic.com/generate_204"
    interval: 300
    timeout: 5000
    lazy: true
rules:
  - GEOIP,CN,DIRECT
  - MATCH,主用
```

  生效效果（未实测，待刷后验证）：健康检查每 300 秒探一次，节点故障后最长约 5 分钟内切换到下一个可用节点；已建立的连接会断、须重连，新连接走新节点；正常时不切换，延迟与单节点直连一致。url-test 的取舍：它持续测延迟、自动选最快的，故障发现更快，但会频繁换出口，不符合“只有不通才切换”的要求，所以不推荐。load-balance 是把连接分摊到多个节点，不提速单连接，也不做故障切换，不推荐。
- HNAT 硬件加速可能绕过 OpenClash 与 adblock-fast，须实机验证（2026-12-08 实测：PassWall2 版关 HNAT 后百度仍走代理，HNAT 不是分流失效的原因；但硬件卸载绕过透明代理是已知风险，刷后重点测百度 IP 与 Google 连通）。
- QoS 只留 eqos-mtk（SQM 启用前须关 HNAT，等于放弃硬件加速）。
- 中国大陆：OpenClash 做国内外 DNS 分流（fake-ip 模式默认，由 Mihomo 解析，国内走国内 DNS、国外走代理 DNS；只在个别需真实 IP 的域名上加 fake-ip-filter 例外，不要整站切 redir-host——redir-host 会把规则匹配降级为 IP 段匹配），NTP 用国内服务器，时区 Asia/Shanghai；IPTV 组播用 igmpproxy + udpxy；OpenClash 国内直连、国外走代理。DNS 衔接（默认即不冲突）：53 端口只有 dnsmasq-full 一家，adblock-fast 只给 dnsmasq 供拦截条目、自己不监听端口；OpenClash 的 DNS 只监听内部端口，不抢 53。
- 安全隐私：防火墙默认 WAN→LAN 拦截，不对外开 LuCI/SSH；UPnP 已编入但默认不启用，用时在 LuCI 里手动开；adblock-fast 拦截广告与追踪，banip 封禁恶意 IP；不做文件共享，攻击面随 NAS 删除而缩小。
- IPv6：IPv4 是 CGNAT（无公网），IPv6 是 Native 公网；WAN6 用 DHCPv6 拿前缀委派，LAN 用 RA + DHCPv6 分 /64，防火墙默认拦 IPv6 入站；三项 IPv6 包已在配置里显式 pin 住（#7 清单已在位，防依赖变化被丢）。
- 内网 NAS（飞牛，独立设备，与路由器 USB 存储无关）：路由器侧不做 NAS 文件共享，但给 NAS 做针对性优化——arpbind 给 NAS 固定 IP；OpenClash 里 NAS 走分流（默认）：国内直连、国外（如 Google）走代理；不给 NAS 做任何端口转发，外网访问只走 WireGuard + DDNS；WoL 可远程唤醒 NAS；nlbwmon 看 NAS 流量。注意：只有 NAS 某项国内服务被代理干扰时，才把 NAS IP 加直连名单——加了后该 IP 全部流量都不走代理，Google 等国外站会打不开。NAS 固定 IP 与分流规则刷后在 LuCI 里配（NAS 内网 IP 由用户定）。
- IPTV：igmpproxy + udpxy 已编入；刷后按运营商配 VLAN/接口（电信/联通/移动的 IPTV VLAN 各地不同，须按光猫与当地口径配），再设 igmpproxy 上行/下行与 udpxy 端口。注意 igmpproxy 无 LuCI 界面（24.10 feeds 里没有该插件），改 /etc/config/igmpproxy 的 UCI 配置。

## 三、使用方法

### 刷机

产物只有 sysupgrade `.bin`，走 U-Boot 网页恢复页直刷；没有 `.itb`。

刷机前备份节点（订阅链接/截图）与 LuCI 备份：PassWall2 的节点不会自动迁移到 OpenClash，须在 OpenClash 里重建（订阅链接须是 Clash 格式，或手动建代理组）；建议不保留设置。

**改 LAN 生效的前提**：99 启动脚本只在全新刷机后首次启动跑一次。LuCI 里刷机时不要勾“保留设置”；U-Boot 恢复页直刷从不保留设置。刷后电脑须改自动获取（DHCP）或固定 192.168.10.x，再进 http://192.168.10.1/；电脑仍是 6.1 段静态 IP 或旧租约时，看到的网关还是 6.1，那是电脑的旧配置，不是路由器的。

### 刷后检查（只留必须手动做的 5 步）

已预置、不用再配：LAN 10.1、DHCP 100–249、无线关、Argon、中文、时区 Asia/Shanghai、IPv6、adblock-fast 已启用 + 三条轻量列表、Mihomo 内核已预装。

1. 设管理员密码，确认无线两个射频均为禁用、服务菜单里有“OpenClash”与“AdBlock-Fast”、没有顶级 NAS 菜单。
2. OpenClash 导入节点（订阅链接须是 Clash 格式，或手动建代理组），策略组选 fallback 并设为默认，测百度搜 IP 应为本地宽带 IP、Google 能打开。
3. 测广告是否被拦、国内域名解析是否正常；某站打不开时，把该域名加入 adblock-fast 白名单或 OpenClash 直连规则。
4. 测 HNAT 是否绕过 OpenClash 与 adblock-fast（百度 IP 仍为本地、广告仍被拦）。
5. IPv6：WAN6 拿到前缀委派，LAN 设备拿到 /64 地址；IPTV 按运营商配好 VLAN/接口后测直播。

仍须手动做的事（预置不了的原因）：节点与订阅（含账号信息）不能进固件；NAS 固定 IP（arpbind）须按实际 NAS 的 IP/MAC 配；IPTV 的 VLAN 各地运营商不同，须按光猫与当地口径配。

### 注意事项

- 128MB 闪存：Mihomo 内核 v1.19.34 已注入 squashfs（解包后 57,344,126 字节；v2 的 .bin 为 28.3MB，v3 预计约 50MB、待编后实测，仍在 128MB 内）；adblock-fast 无大二进制，规则文件在 tmpfs 里（约 7.8MB）；/overlay 余量比 v1 宽裕，空间紧张时仍可插 USB 3.0 U 盘扩容 /overlay（USB 驱动已编进固件）。
- NTFS 靠内核 ntfs3；ntfs-3g 与之冲突，不得加回。
- 每次重新运行都会拉取最新源码和软件包。
- 不保留设置重刷会丢 U 盘 extroot 挂载点配置：盘里数据还在，刷完按原步骤（挂载点 /overlay、ext4）再加一次。

## 四、配置调整变更历史

### OpenClash 版变更说明（2026-12-09，相对标准版 #10）

底版：标准版 #10（B 库 commit `84d4d03`，运行 #10 编成，配置 SHA256 `eb109fa7…`，92 包）。只换代理，其余原样保留（LAN 10.1、DHCP 100–249、IPv6 三项、p910nd、AdGuardHome、eqos-mtk、TurboACC-MTK/HNAT/WARP、USB 扩容驱动、Argon、定时检查）。

删除（−11 包）：luci-app-passwall2 + 中文包、sing-box、chinadns-ng（只供 PassWall2 用）、tcping、geoview、v2ray-geoip、v2ray-geosite、luci-app-passwall2_Basic_Core_SingBox、luci-app-passwall2_Nftables_Transparent_Proxy、luci-app-passwall2_INCLUDE_Haproxy（HAProxy 二进制只随该子选项进，OpenClash 用自带策略组，不用它）。luci-compat 保留（OpenClash 也要它）。

新增（+12 包）：luci-app-openclash（上游 v0.48.002，2026-10-12 发布，PKGARCH all，中文内置，无独立语言包）+ 其上游 DEPENDS 显式 pin 住：dnsmasq-full、bash、curl、ca-bundle、ip-full、ruby、ruby-yaml、kmod-tun、unzip、kmod-inet-diag、kmod-nft-tproxy。

改动文件：diy-part1.sh（passwall2 + passwall_packages 两个源换成 openclash 一个源，vernesong/OpenClash，dev 分支；AdGuardHome LuCI clone 不动）、build.yml（产物名加 `-OpenClash`、ccache key 加 `openclash`，其余沿用 #10 已验证版）、README.md（本文件）。diy-part2.sh 与 99-n60pro-defaults 原样不动。

包数 92→93，配置 SHA256 `8cfd4b6d…`。未编、未推库。

### OpenClash 版 v3（待编，2026-12-09，相对 v2）
- 一键 extroot 脚本（用户 2026-12-09 定加入）：新增 `files/usr/bin/n60pro-extroot.sh`，99 脚本首次启动时在 LuCI 系统 > 自定义命令里预置一条“U盘扩容 /overlay (extroot)”，点 Run 即做完：校验 /dev/sda1 为 ext4、确认未已扩容、挂到 /mnt/sda1、清掉盘上旧 overlay 副本（防旧版 PassWall2 配置残留污染新 overlay；盘上有非 overlay 数据时拒绝、不删）、tar 拷 /overlay、校验（关键文件 + 大小 ±5%）、加 fstab 挂载点（已存在则不重复加）、3 秒后重启；重启后 `df -h /overlay` 应为 /dev/sda1 约 54 GiB。沙箱桩测试通过：空盘拷后与源完全一致、fstab 调用正确、旧副本被清干净、非 overlay 数据拒绝退出。build.yml 加门禁：脚本必须在位且可执行，否则编译失败。
- 注意：脚本不是开机自动扩容——空盘直接挂成 /overlay 会丢配置，复制那步省不掉，所以仍须刷后手动点一次；每次不保留设置重刷后 fstab 丢了要重跑，盘里数据还在。
- Mihomo 内核预装做法已定（2026-12-09 用户定方案 A）：插件 0.47.156（dev feed）+ 内核 v1.19.34。v2 的 `CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y` 已证实上游不存在（根因核查），v3 改 diy-part2.sh 编译时注入：从 MetaCubeX/mihomo releases 下载钉死版本的 mihomo-linux-arm64-v1.19.34.gz（20,684,679 字节，SHA256 `daaf78a6…b50f`，2026-12-09 下载原文件本地复核一致，解包后为 ARM aarch64 ELF、内含 v1.19.34 字串），校验通过后解包为 `files/etc/openclash/core/clash_meta`，下载/校验/解包任一步失败即停编；build.yml 加门禁验内核在位且可执行。OpenClash 官方 core 浮动版不采用（无钉版本、无 SHA）。
- 2026-12-09 全量核查修正（v2 的 6 个丢包 + 文本错误，见根因核查）：
  - 补全：`luci-app-temp-status`——第三方包，官方 feeds 里没有，diy-part1.sh 从 gSpotx2f/luci-app-temp-status clone 进 package/（24.10 可用 0.7.1-r2），build.yml 加门禁验 Makefile 在位；只影响状态页 CPU 温度显示。
  - 补全（改名）：`luci-app-opkg` 死行换成真包名 `luci-app-package-manager`（24.10 取代 opkg 界面，Software 页由此提供）。
  - 不补（无 24.10 来源）：`luci-app-igmpproxy`——官方 24.10 luci 索引无此包，网上无维护版，不塞旧版进主路由；守护进程与默认配置都在，IPTV 组播代理功能在，缺的只是 LuCI 界面，VLAN/接口本就按运营商手配 UCI（见刷后检查第 5 步），死行已删。
  - 改名无害、只改注释：`miniupnpd`→实际编为 `miniupnpd-nftables` 2.3.9、`rrdtool`→`rrdtool1` 1.0.50、`luci-i18n-argon-config-zh-cn` 死行已删（Argon 2.4.3 配置内置）、`luci-i18n-adblock-fast-zh-cn` 存在且由 LuCI 语言选择自动拉入（v2 报告“不存在”是错的）。
  - 文本修正：内核是 Meta（Mihomo），不是 Smart；固件约 28MB→约 50MB（待编后实测），不是 46MB→70MB；插件 dev 版是 0.47.156（不是 0.48.019，该版本不存在），master 为 0.48.002。
  - 包数 90→88（删 argon-config i18n、igmpproxy LuCI 两行死配置；opkg 换名不计数；temp-status 本已在数内）。配置 SHA256 `a8b5b277…`，四脚本（diy-part1/diy-part2/99/extroot）均过 `bash -n` + `sh -n`，死行已清，内核注入与 temp-status、extroot 三处门禁均已入 build.yml。未推库、未触发编译，等你确认后一次推。
- 便利性三项（2026-12-09 用户定全加，相对 v3 定稿，包数与配置 SHA 不变）：
  - 升级保留节点：新增 `files/etc/sysupgrade.conf`，保留 `/etc/openclash/`（节点、订阅、自定规则），LuCI 系统内升级不再丢节点；U-Boot 直刷仍不保留。注意：保留会连 `/etc/openclash/core/clash_meta` 一起保留，换新版内核前须先在运行的路由器上删掉该文件，否则旧内核会盖住新内核。
  - 自定义命令再加两条：99 脚本预置“重启 OpenClash”（`/etc/init.d/openclash restart`）与“重启网络”（`/etc/init.d/network restart`），点一下恢复，不用 SSH 或拔电；点重启网络后 LuCI 页面本身会断约 30 秒，刷新即可。
  - 预置每周定时重启：99 脚本设 autoreboot 每周日 03:00 重启（与每周上游检查同时间，服务默认已启用 S50autoreboot），约一分钟断网，不想要在 LuCI 系统 > 定时重启里关掉。

### OpenClash 版 v2 变更说明（2026-12-09，相对 OpenClash 版 v1）

底版：OpenClash 版 v1（配置 SHA256 `8cfd4b6d…`，93 包，未编、未推库）。v2 只做三类改动：去广告换方案、OpenClash 预装内核、统计简化；其余原样保留。

改动（包数 93→90）：
- 删 AdGuardHome 两行（−2）：`adguardhome`、`luci-app-adguardhome`，diy-part1.sh 里 clone rufengsuixing LuCI 的那行同步删除。原因：用户 2026-12-09 定更换（此前 2026-11-18 “留 AdGuardHome、不换 adblock”的决定已被本次决定取代）；AdGuardHome 核心须另行下载（2026-12-09 实测点“更新核心版本”无效）、二进制约 40MB、占 53/3000 端口须与 OpenClash 衔接。删后 53 端口只剩 dnsmasq-full、3000 端口空闲，无残留。
- 加 adblock-fast 两行（+2）：`adblock-fast`、`luci-app-adblock-fast`（官方 feeds，v1.2.4-r4；无独立语言包，不加）。99 脚本预置启用 + 三条轻量列表（StevenBlack、1Hosts-Lite、AdAway，合计约 7.8MB），其余大列表关闭。效果与 AdGuardHome 接近（DNS 层拦截，差距约 5–10%，主要在统计/自定义规则/DoH 这些附加功能），负载更低（无独立服务，dnsmasq 顺带拦截）。
- 删 vnstat2 三行（−3）：`vnstat2`、`luci-app-vnstat2`、`luci-i18n-vnstat2-zh-cn`。接口总量历史与 statistics 流量曲线、LuCI 实时图、nlbwmon 总量重复；删后状态页仍有实时流量、nlbwmon 按设备流量、statistics 历史曲线（statistics 是用户 2026-11-18 定加回的，保留）。
- OpenClash 预装 Mihomo 内核（包数不变，新增 `CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y`）：上游 Makefile 的官方选项（dev 分支 v0.48.019，2026-12-09 实取原文），编译时下载 Meta 内核（arm64）装进 `/etc/openclash/core/clash_meta`，刷后不用再手动更新内核。代价：包变架构专属（只本机型，无妨）、核心版本跟 core/master 浮动、固件约 +20–30MB。
  - 【2026-12-09 根因核查修正：本段两处皆错——上游根本没有 `INCLUDE_CORE` 选项，v2 实际未预装内核；dev 版是 0.47.156，v0.48.019 不存在。v3 已改 diy-part2.sh 编译时注入（方案 A），见上节。】
- OpenClash 版本引用同步最新：dev 分支 Makefile 已从 v0.48.002（2026-10-12）漂到 v0.48.019（2026-12-09 实取），DEPENDS 未变；上游 padavanonly HEAD 仍为 `ec9ef10e…`（2026-07-23），无变化，定时检查仍会跳过。【修正：v0.48.019 不存在，dev 实为 0.47.156，见 v3 一节。】
- 99 脚本新增 adblock-fast 预置一节；其余预置（LAN 10.1、DHCP、IPv6、无线关、时区、Argon、中文）原样保留。
- build.yml 不动（产物名已带 `-OpenClash`，无 AdGuardHome 字样，工作流逻辑不变）。

去重与冲突核对（v2 全量）：去广告只留 adblock-fast（旧 adblock、SmartDNS、AdGuardHome 均已删）；代理只留 OpenClash（PassWall2/sing-box 已删）；QoS 只留 eqos-mtk（SQM 已删）；DNS 分流只留 OpenClash；统计只留 nlbwmon + statistics；NTFS 只留内核 ntfs3（ntfs-3g 已删）。端口：53 只有 dnsmasq-full（adblock-fast 不监听、OpenClash DNS 只监听内部端口），80 只有 LuCI，3000 空闲（AdGuardHome 已删），9100 只有 p910nd，9090 为 OpenClash 面板（仅 LAN）；无冲突。依赖：adblock-fast 的 DEPENDS（curl、resolveip、ucode 等）与 OpenClash 的 DEPENDS（dnsmasq-full、bash、curl、ca-bundle、ip-full、ruby、ruby-yaml、kmod-tun、unzip）无互斥；ruby/ruby-yaml 是 OpenClash 上游 DEPENDS 原文，必须保留（OpenClash 的 LuCI 脚本用 ruby 解析配置，删了会启动失败）；kmod-tun、kmod-nft-tproxy、kmod-inet-diag、luci-compat 均已在位（上游 config 段自动选上 + 配置显式 pin 住）。

未编、未推库。

### 标准版 #8 变更说明（2026-12-07，相对 #7）

新增（+3 包，均为显式 pin 住已有底包）：odhcpd-ipv6only（LAN RA + DHCPv6 分 /64）、odhcp6c（WAN6 拿前缀委派）、luci-proto-ipv6；99 脚本新增 IPv6 一节（WAN6 DHCPv6 + reqprefix auto、LAN ip6assign 64、RA server + DHCPv6 server + ra_management 1）。

删除（−4 包）：luci-app-accesscontrol（死行，24.10 编不出，#7 清单为 0）；hd-idle + 界面（NAS 硬盘休眠）；luci-app-diskman + 中文包（NAS 磁盘管理）。p910nd 打印机曾随 NAS 删，用户定保留，已加回。

修改：LAN 6.1 改 10.1（DHCP 10.100–249，AP 拟 10.2，须不保留设置刷机）；diy-part2 NAS 菜单移动改分项判断（有哪项移哪项）；NAS 代理策略更正为走分流（国内直连、国外走代理，直连名单按 IP，加了后 Google 打不开）。

包数 94→92，配置 SHA256 `eb109fa7…`。#8 .bin 已编成：44,881KB（约 46MB），小于 #7 的 48MB，128MB 闪存不会超。

2026-12-07 21:57 补记（LAN 仍是 6.1 的原因与修复）：#8 刷后网关仍是 6.1。核查：build.yml 确有 `mv files openwrt/files`，99 脚本在镜像里；脚本写法也正确。最可能的原因：① 刷机时勾了“保留设置”，旧的 /etc/config/network（6.1）被恢复；② 电脑仍是 6.1 段静态 IP 或旧 DHCP 租约，看到的网关是电脑自己的旧配置。修复：99 脚本加固——LAN 掩码、DHCP 范围（100–249）与租期显式写死，并写 logger（刷后在系统日志搜 n60pro-defaults 可核对是否跑过）。本次重编为标准版 #9，包数不变（92 包）。重刷须不保留设置（U-Boot 恢复页直刷从不保留设置，最稳）；刷后电脑须改自动获取（DHCP）或固定 192.168.10.x，否则电脑仍走旧网关 6.1。

2026-12-08 更正（#9 实测推翻上段推测）：#9 产物下载解包实测，99 脚本内容正确（10.1、掩码、DHCP 100–249、12h、logger），但在镜像里的路径是 `/files/etc/uci-defaults/99-n60pro-defaults`，不在 `/etc/uci-defaults/` 下，首次启动根本不会执行。#8 刷后仍 6.1 的真正原因是这个，不是保留设置或电脑旧 IP。成因：build.yml 的 `mv files openwrt/files` 在 openwrt/files 已存在时把 files 整个移进其内，变成 openwrt/files/files/...，叠加后即镜像里的 `/files/...`。修复见 #10。

### 标准版 #9 变更说明（2026-12-08，相对 #8）

相对 #8 只改 99 启动脚本加固，不改配置与包清单：LAN 掩码、DHCP 范围（100–249）与租期（12 小时）显式写死，并写 logger；包数不变（92 包，配置 SHA256 `eb109fa7…`）。目的：让新刷的默认网关就是 10.1，不用再手动改。

编成：运行 #9（run 47837187659），耗时 2h 18m 3s，Success，提交 `9129542`；产物 `ImmortalWrt-24.10-6.6-Padavanonly-N60Pro_netcore_n60-pro_202612080020`，87 MB ZIP，SHA256 `8de0c353b0572a1021c456461e6e6159584e9b9d4faa86e0fe0f329b1be85a86`。2026-12-08 已下载解包核对：.bin 为 `immortalwrt-mediatek-filogic-netcore_n60-pro-squashfs-sysupgrade.bin`，45,957,933 字节，SHA256 `3176d659…`，与包内 sha256sums 一致；manifest 395 行（非 92，92 为源配置口径，产物直接数为 395 行、config.buildinfo 的 `CONFIG_PACKAGE_=y` 为 137 行）；p910nd、AdGuardHome、PassWall2、sing-box 均在位，accesscontrol/hd-idle/diskman 确认已删，IPv6 三项在位。但 99 脚本在镜像里放错位置（见 #8 补记的 12-08 更正），LAN 不会变 10.1，**这版别刷**。

2026-12-08 用户定：这版暂不刷，留待后面使用（当前路由器 LuCI 里已手动改成 10.1 且能进、BBR 已选，不急）。刷时：先备份节点与 LuCI，走 U-Boot 恢复页直刷，不要勾“保留设置”；刷完在系统日志搜 n60pro-defaults 核对 99 脚本跑过，再核 LAN 10.1、DHCP 池与 IPv6；U 盘 extroot 挂载点配置会丢，盘里数据还在，刷完按原步骤再加一次。

### 标准版 #10 变更说明（2026-12-08，相对 #9）

只改 build.yml 的 `Load custom configuration` 一步，不改配置与包清单（92 包口径不变）：`mv files openwrt/files` 改为 `mkdir -p openwrt/files` + `cp -a files/. openwrt/files/` 合并，目标已存在也不嵌套；并加门禁——99 脚本必须在 `openwrt/files/etc/uci-defaults/99-n60pro-defaults`，且不得出现 `openwrt/files/files`，否则编译直接失败，不出坏固件。目的：让 99 脚本真正落到镜像的 `/etc/uci-defaults/` 下，新刷默认网关就是 10.1。编成后须先解包核对 99 脚本路径再刷。

编成：运行 #10（run 47970414434），2026-12-08 10:23 手动触发，耗时 51m 49s，Success，提交 `84d4d03`；产物 `ImmortalWrt-24.10-6.6-Padavanonly-N60Pro_netcore_n60-pro_202612081115`，87 MB，SHA256 `0a1780dd2efbba3b08a61d17684bd7d98c7bd520af169243025a4f7c72725c33`。99 脚本位置已解包核对通过（2026-12-08 13:31：99 脚本在镜像里正确位置 /etc/uci-defaults/99-n60pro-defaults，内容正确，rootfs 无顶层 /files 目录；可以刷）。

### 修订记录

| 时间 | 版本 | 变更内容 |
|---|---|---|
| 2026-11-16 21:03 | 社区版基线 #4 | B 库建库；基线编成（.bin 41,921KB，ImmortalWrt 24.10-SNAPSHOT r33648，内核 6.6.133） |
| 2026-11-18 11:13 | 标准版 #5 | 标准版首次编成（97 包，.bin 55,522,093 字节，SHA256 `a2ba92fb…`） |
| 2026-11-18 22:12 | 标准版 #6 | 编成（97 包，.bin 55,522,093 字节，SHA256 `d4997eb9…`）；NAS 菜单并入服务、无线默认关双保险 |
| 2026-11-18 22:47 | 标准版 #6（未重编） | 文件浏览器已删（配置 94 包，SHA256 `a6f87c4d…`），已推库 |
| 2026-11-18 23:58 | 标准版 #6（未重编） | README 按四类口径重写并增加修订记录（本条） |
| 2026-11-19 02:11 | 标准版 #7 | 编成（94 包，文件浏览器已删；.bin 48,046,893 字节，SHA256 `1fdfe433…`） |
| 2026-11-19 08:09 | 标准版 #7（未重编） | README 口径调整：删“未包含”与“当前构建”两节，历史记录只留修订记录；README 只说明当前版本 |
| 2026-11-20 10:40 | 标准版 #7（未重编） | README 修正：上网管控删 accesscontrol，只留 banip（#7 manifest 414 行核对无此包） |
| 2026-12-07 | 标准版 #8 | 编成（92 包，.bin 44,881KB，约 46MB；运行 #8，耗时 1h 11m 40s，Success）；LAN 改 10.1（推翻 11-18 留 6.1）；删 accesscontrol 死行；删 hd-idle/diskman，p910nd 保留；IPv6 三项显式 pin 住 + 99 脚本加 IPv6 设置；中国大陆优化与安全隐私写入说明；已推（commit `7e0419f4`） |
| 2026-12-08 | 标准版 #9 | 编成（运行 #9，耗时 2h 18m 3s，Success，提交 `9129542`；产物 87 MB ZIP，SHA256 `8de0c353…`；.bin 45,957,933 字节，SHA256 `3176d659…`，已下载解包核对）；99 脚本加固（LAN 掩码、DHCP 100–249、租期 12h 显式写死，加 logger），包数不变（92 包）；**实测 99 脚本在镜像里放错位置（/files/...），LAN 不会变 10.1，别刷**；2026-12-08 10:25 用户定只删 #9：运行记录与产物已删（运行页与产物页均 404），本地 ZIP 已删；此版已不存在，别刷 |
| 2026-12-08 | 标准版 #10 | 编成（运行 #10，耗时 51m 49s，Success，提交 `84d4d03`；产物 87 MB，SHA256 `0a1780dd…`；99 脚本位置已解包核对通过，可以刷）；只改 build.yml：`mv files openwrt/files` 改为 `cp -a files/. openwrt/files/` 合并 + 99 脚本位置门禁，修 99 脚本放错位置的问题；配置与包清单不变 |
| 2026-12-08 | 标准版 #10（未重编） | build.yml 加定时检查：每周日 03:00 比对上游 HEAD，有更新才编（commit `3a7117c`）；手动触发永远编；编成后自动记录上游 sha 到 `last-built-upstream-sha.txt`；上游最后一次提交为 2026-07-23（`ec9ef10e…`），已四个多月未动，定时检查大概率跳过 |
| 2026-12-09 | OpenClash 版（未编） | 基于标准版 #10（配置 SHA256 `eb109fa7…`，92 包）只换代理：删 PassWall2 全套 11 包，加 OpenClash + 依赖 12 包，包数 92→93，配置 SHA256 `8cfd4b6d…`；diy-part1 源换成 vernesong/OpenClash（dev 分支）；build.yml 产物名加 `-OpenClash`、ccache key 加 `openclash`；未推库、未触发编译 |
| 2026-12-09 | OpenClash 版 v2（未编） | 相对 v1：删 AdGuardHome（用户定换 adblock-fast，旧“留 AdGuardHome 不换”决定作废）、加 adblock-fast + LuCI（v1.2.4-r4，99 脚本预置启用 + 三条轻量列表）、删 vnstat2（统计去重）、OpenClash 预装 Mihomo 内核（`CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y`，dev 分支已漂到 v0.48.019）；包数 93→90，配置 SHA256 `3865f8a5…`；diy-part1 删 AdGuardHome clone 行；build.yml 不动；刷后检查缩到 5 步；未推库、未触发编译 |【2026-12-09 修正：INCLUDE_CORE 选项与 v0.48.019 皆不存在，v2 实际未预装内核，见 v3 一节。】
