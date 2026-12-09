#!/bin/bash
# diy-part1.sh - add third-party feeds (runs inside openwrt/ before feeds update)
#
# v20261209-v2 (2026-12-09): OpenClash feed only. OpenClash is NOT in the official
# ImmortalWrt feeds, so one third-party feed is required:
# - openclash: luci-app-openclash itself
#   (vernesong/OpenClash, dev branch; the repo root directly contains the
#   luci-app-openclash/ package directory, so scripts/feeds recognises it
#   as a feed package without cloning a subdirectory first.)
# Branch is dev: upstream install.sh (dev branch) and the Releases are built
# from dev. dev 分支 Makefile 实取 PKG_VERSION:=0.47.156（SourceDateEpoch
# 2026-11-11），master 为 0.48.002（2026-10-12）；v2 报告写的“dev 已漂到
# v0.48.019”是错的，该版本不存在。dev 浮动，不钉 commit hash（pinning a commit
# hash failed in B #2: `git clone --branch` does not accept a 40-char hash,
# "fatal: Remote branch <sha> not found in upstream origin").
# The workflow then runs `./scripts/feeds update -a && ./scripts/feeds install -a`,
# so this feed is picked up automatically. The grep guard makes the
# script idempotent if it ever runs twice.
# Verified against upstream Makefile (luci-app-openclash/Makefile, dev 0.47.156):
# PKG_NAME:=luci-app-openclash, PKGARCH:=all, DEPENDS +dnsmasq-full +bash
# +curl +ca-bundle +ip-full +ruby +ruby-yaml +kmod-tun +unzip; the Mihomo core
# is injected at build time by diy-part2.sh (see n60-pro.config), NOT by any
# upstream Makefile option — there is no INCLUDE_CORE option upstream.
grep -q '^src-git openclash ' feeds.conf.default || echo 'src-git openclash https://github.com/vernesong/OpenClash.git;dev' >> feeds.conf.default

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
