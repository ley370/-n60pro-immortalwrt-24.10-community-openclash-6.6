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
# from dev (latest v0.48.019, 2026-12-09实取 dev 分支 Makefile 原文；v1 核的是
# v0.48.002，2026-10-12，DEPENDS 未变）；it floats, no hash pinning
# (pinning a commit hash failed in B #2: `git clone --branch` does not accept
# a 40-char hash, "fatal: Remote branch <sha> not found in upstream origin").
# The workflow then runs `./scripts/feeds update -a && ./scripts/feeds install -a`,
# so this feed is picked up automatically. The grep guard makes the
# script idempotent if it ever runs twice.
# Verified against upstream Makefile (luci-app-openclash/Makefile, v0.48.019):
# PKG_NAME:=luci-app-openclash, PKGARCH:=all, DEPENDS +dnsmasq-full +bash
# +curl +ca-bundle +ip-full +ruby +ruby-yaml +kmod-tun +unzip; the Mihomo core
# is now included at build time (CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y,
# see n60-pro.config), no longer downloaded on first run from LuCI.
grep -q '^src-git openclash ' feeds.conf.default || echo 'src-git openclash https://github.com/vernesong/OpenClash.git;dev' >> feeds.conf.default

# v2 (2026-12-09): AdGuardHome LuCI clone 已删。用户定 AdGuardHome 换 adblock-fast；
# adblock-fast + LuCI 均在 24.10 官方 feeds 里（openwrt/packages、openwrt/luci），
# 不用再 clone rufengsuixing/luci-app-adguardhome。旧 clone 行删除，见 n60-pro.config
# “v2 已删除”一节与 README 修订记录。
