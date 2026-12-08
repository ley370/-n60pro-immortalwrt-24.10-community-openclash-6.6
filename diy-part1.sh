#!/bin/bash
# diy-part1.sh - add third-party feeds (runs inside openwrt/ before feeds update)
#
# v20261209 (2026-12-09): OpenClash feed. OpenClash is NOT in the official
# ImmortalWrt feeds, so one third-party feed is required:
# - openclash: luci-app-openclash itself
#   (vernesong/OpenClash, dev branch; the repo root directly contains the
#   luci-app-openclash/ package directory, so scripts/feeds recognises it
#   as a feed package without cloning a subdirectory first.)
# Branch is dev: upstream install.sh (dev branch) and the Releases are built
# from dev (latest v0.48.002, 2026-10-12); it floats, no hash pinning
# (pinning a commit hash failed in B #2: `git clone --branch` does not accept
# a 40-char hash, "fatal: Remote branch <sha> not found in upstream origin").
# The workflow then runs `./scripts/feeds update -a && ./scripts/feeds install -a`,
# so this feed is picked up automatically. The grep guard makes the
# script idempotent if it ever runs twice.
# Verified against upstream Makefile (luci-app-openclash/Makefile, v0.48.002):
# PKG_NAME:=luci-app-openclash, PKGARCH:=all, DEPENDS +dnsmasq-full +bash
# +curl +ca-bundle +ip-full +ruby +ruby-yaml +kmod-tun +unzip; no Mihomo
# binary is bundled -- the core is downloaded on first run from LuCI.
grep -q '^src-git openclash ' feeds.conf.default || echo 'src-git openclash https://github.com/vernesong/OpenClash.git;dev' >> feeds.conf.default

# 2026-11-18 标准版：AdGuardHome 的 LuCI 界面（rufengsuixing/luci-app-adguardhome v1.8）。
# 24.10 的 feed 里没有 luci-app-adguardhome（immortalwrt/luci openwrt-24.10 分支无此目录；
# master 分支是另一个重写版，要求 adguardhome >= 0.107.73，而 24.10 feed 只有 0.107.57）。
# 作者文档的用法是编译时把仓库 clone 进软件包目录；与 openclash feed 同样跟 dev 浮动、不钉哈希。
# 编译后以 .manifest 中 luci-app-adguardhome 在位为准。
[ -d package/luci-app-adguardhome ] || git clone --depth 1 https://github.com/rufengsuixing/luci-app-adguardhome.git package/luci-app-adguardhome
