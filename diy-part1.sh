#!/bin/bash
# diy-part1.sh - add third-party feeds (runs inside openwrt/ before feeds update)
#
# v20261210 修复（run #8 根因）：feeds install 是“先装先赢”：同一包名在
# 多个 feed 里时，先处理的 feed 胜出，后面的被跳过（scripts/feeds install
# 逻辑：已装即 return 0，除非 core 包加 -f 强制覆盖；luci-app-openclash
# 不是 core 包，-f 不适用）。feeds.conf.default 默认顺序是 packages、luci、
# routing……，旧写法把 openclash 追加到末尾，官方 luci 的 0.47.156（24.10，
# 2026-12-10 核）先装、dev 的 0.48.020 被跳过——run #8 实测即因此编出
# 0.47.156（构建日志 07:11:17 "Installing package 'luci-app-openclash'
# from luci"，dev feed 虽已正常 clone 但从未被安装）。因此这里把 openclash
# 源插到 luci 源之前（sed 锚点 ^src-git luci ），dev 0.48.020 先装先赢。
# grep 守卫保证幂等（跑两次不重复加）。门禁验顺序，错即停编。
# 2026-12-22 钉版：dev 浮动是失控链一环（插件 0.48.022->0.48.025 未经
# 验收自动进固件）。feeds 钉 commit 用 ^<hash> 语法（;<hash> 会被当分支名，
# B #2 失败即此因）。钉 0.48.022 提交 14300c3，升级须改此行并重新验收。
# The workflow then runs `./scripts/feeds update -a && ./scripts/feeds install -a`,
# so this feed is picked up automatically.
# Verified against upstream Makefile (luci-app-openclash/Makefile, dev 0.48.020):
# PKG_NAME:=luci-app-openclash, PKGARCH:=all, DEPENDS +dnsmasq-full +bash
# +curl +ca-bundle +ip-full +ruby +ruby-yaml +kmod-tun +unzip; the Mihomo core
# is injected at build time by diy-part2.sh (see n60-pro.config), NOT by any
# upstream Makefile option — there is no INCLUDE_CORE option upstream.
if ! grep -q '^src-git openclash ' feeds.conf.default; then
  sed -i '/^src-git luci /i src-git openclash https://github.com/vernesong/OpenClash.git^14300c3baf8a04971732c52c3179ddcd420f1fb7' feeds.conf.default || { echo "diy-part1: ERROR: failed to insert openclash feed before luci"; exit 1; }
fi
grep -q '^src-git openclash ' feeds.conf.default || { echo "diy-part1: ERROR: openclash feed missing in feeds.conf.default"; exit 1; }
# 门禁：openclash 源必须在 luci 源之前，否则 dev 0.48.020 会被官方 0.47.156 抢先（run #8 教训）。
if [ "$(grep -n '^src-git openclash ' feeds.conf.default | cut -d: -f1)" -gt "$(grep -n '^src-git luci ' feeds.conf.default | cut -d: -f1)" ]; then
  echo "diy-part1: ERROR: openclash feed is after luci feed (dev 0.48.020 would lose to official 0.47.156)"
  exit 1
fi
echo "diy-part1: openclash dev feed inserted before luci"

# v3 (2026-12-09): luci-app-temp-status clone。CPU 温度显示插件，第三方包，
# 不在官方 feeds 里（24.10 官方 luci 索引无此包，v2 编译时 defconfig 已丢弃
# 该行）。gSpotx2f/luci-app-temp-status 仓库根目录即包目录（Makefile 在根目录），
# 与本仓库其他 DIY clone 同一做法；24.10 可用预编译包为 0.7.1-r2。
# clone 失败或 Makefile 缺失即报错停编，不出缺温度的静默坏固件（门禁在 build.yml）。
if [ ! -d package/luci-app-temp-status ]; then
  git clone --depth=1 https://github.com/gSpotx2f/luci-app-temp-status package/luci-app-temp-status || { echo "diy-part1: ERROR: luci-app-temp-status clone failed"; exit 1; }
fi
test -f package/luci-app-temp-status/Makefile || { echo "diy-part1: ERROR: luci-app-temp-status/Makefile missing after clone"; exit 1; }

# v2 (2026-12-09): AdGuardHome LuCI clone 已删。用户定 AdGuardHome 换 adblock-fast；
# adblock-fast + LuCI 均在 24.10 官方 feeds 里（openwrt/packages、openwrt/luci），
# 不用再 clone rufengsuixing/luci-app-adguardhome。旧 clone 行删除，见 n60-pro.config
# “v2 已删除”一节与 README 修订记录。
