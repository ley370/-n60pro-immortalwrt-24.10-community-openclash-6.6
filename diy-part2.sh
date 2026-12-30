#!/bin/bash
# diy-part2.sh - post-config tweaks (runs inside openwrt/ after .config is loaded)
# Wireless-off + Argon default theme + Chinese UI are set by
# files/etc/uci-defaults/99-n60pro-defaults-20261214-20261214 on first boot.
#
# Rust host build fix (2026-11-15, build #2 failed on this):
# The host rustc (1.96.0) tries to download a prebuilt LLVM from Rust CI
# (`download-ci-llvm`), but that CI artifact URL returns 404, so the whole
# build fails with "ERROR: failed to download llvm from ci".
# Fix: force the Rust package to build LLVM from source instead.
# (Known upstream issue: https://github.com/immortalwrt/packages/issues/1854)
# Side effect: LLVM compiles from source, adding roughly 1 hour to the build.
sed -i 's/ci-llvm=true/ci-llvm=false/g' feeds/packages/lang/rust/Makefile
if grep -q 'ci-llvm=false' feeds/packages/lang/rust/Makefile; then
  echo "diy-part2: rust download-ci-llvm disabled"
else
  echo "diy-part2: WARNING: ci-llvm pattern not found in feeds/packages/lang/rust/Makefile"
fi

# 2026-12-13 双内核（用户定）：Meta 内核走上游原版选项
# CONFIG_LUCI_APP_OPENCLASH_INCLUDE_CORE=y（vernesong/OpenClash dev 分支
# Makefile 新增，2026-12-09 时不存在、现已真实存在），编译时下载浮动最新
# Meta 内核装入 /etc/openclash/core/clash_meta，不再 diy 钉版注入。
# Smart 内核上游无编译选项，这里 diy 下载注入为离线备份二进制
# files/etc/openclash/core/clash_smart。注意：OpenClash 插件本身只认
# clash_meta 一个路径（init.d/openclash 与 openclash_core.sh 均如此，
# 靠 clash_meta -v 是否含 smart 判型），clash_smart 不会被自动启用；
# 离线切换 Smart：cp /etc/openclash/core/clash_smart /etc/openclash/core/clash_meta
# 后在 LuCI 启用 Smart（-v 含 smart，插件不再联网下载）；切回 Meta：
# rm /etc/openclash/core/clash_meta（删 overlay 副本，露出 squashfs 内
# 原版 Meta）后关闭 Smart。2026-12-22 起钉版（见下 SMART_PIN/META_PIN）。
# 2026-12-22 钉版：Smart=master 通道 e18b3df（alpha-smart-gdaf3ad0，
# run #22 实测版，离线备份）；Meta=dev 通道 b39bb7f（alpha-gaf0c8cd，
# 12-11，提交已入官方 v1.19.35，默认运行）。在线更新
# 12-14 把内核换成 dev 通道 alpha-smart-1348c4d（55.8M 未 UPX）后 12-22
# OOM 失控；固件只许钉版，sha256 不符直接停编，不出未验收内核。
SMART_PIN="e18b3dfd13ae0eed92c6f0c05b6303923d1e765f"
META_PIN="b39bb7f42777"
SMART_SHA256="a86696431844cd414ea511691a609dbd3ab88ddc1797541a3458d3491208fbbd"
META_SHA256="ed66f30ed928670fa260658653f33e9d701bfca342f0b8811e0a6f54a2fb2b88"
SMART_URL="https://raw.githubusercontent.com/vernesong/OpenClash/${SMART_PIN}/master/smart/clash-linux-arm64.tar.gz"
SMART_TGZ="/tmp/clash-smart-linux-arm64.tar.gz"
echo "diy-part2: downloading Smart core (pinned ${SMART_PIN}) ..."
curl -fsSL --connect-timeout 30 --retry 3 -o "${SMART_TGZ}" "${SMART_URL}" || { echo "diy-part2: ERROR: Smart core download failed (${SMART_URL})"; exit 1; }
mkdir -p files/etc/openclash/core /tmp/clash-smart-extract
tar -xzf "${SMART_TGZ}" -C /tmp/clash-smart-extract clash || { echo "diy-part2: ERROR: Smart core untar failed"; exit 1; }
install -m 0755 /tmp/clash-smart-extract/clash files/etc/openclash/core/clash_smart || { echo "diy-part2: ERROR: Smart core install failed"; exit 1; }
if [ ! -x files/etc/openclash/core/clash_smart ] || [ "$(stat -c %s files/etc/openclash/core/clash_smart)" -lt 10000000 ]; then
  echo "diy-part2: ERROR: clash_smart missing or suspiciously small after unpack"
  exit 1
fi
if [ "$(sha256sum files/etc/openclash/core/clash_smart | awk '{print $1}')" != "$SMART_SHA256" ]; then
  echo "diy-part2: ERROR: clash_smart sha256 != pinned gdaf3ad0"; exit 1
fi
echo "diy-part2: Smart core injected pinned gdaf3ad0 ($(stat -c %s files/etc/openclash/core/clash_smart) bytes)"
rm -rf "${SMART_TGZ}" /tmp/clash-smart-extract

# 2026-11-18: NAS 菜单并入服务（用户要求；标准版 #5 实测：NAS 下只有硬盘休眠与 p910nd 两项）。
# hd-idle 与 p910nd 的 menu.d 把入口注册在 admin/nas 下；改到 admin/services 后 NAS 一级菜单自动消失。
# 注意：menu.d 在 feeds 安装后才存在，必须放 diy-part2.sh（diy-part1.sh 时还没有）。
# 2026-12-07: 定位改家庭网络中枢、不做 NAS 功能，hd-idle / diskman 已从配置删，
# p910nd 2026-12-07 19:09 用户定保留。两项分开判断：存在哪项就移哪项，不存在即跳过，
# 避免 sed 对不存在的文件报错；移完后无包注册在 admin/nas 下，顶级 NAS 菜单消失。
if [ -f feeds/luci/applications/luci-app-hd-idle/root/usr/share/luci/menu.d/luci-app-hd-idle.json ]; then
  sed -i 's|"admin/nas/hd_idle"|"admin/services/hd_idle"|' feeds/luci/applications/luci-app-hd-idle/root/usr/share/luci/menu.d/luci-app-hd-idle.json
  if grep -q '"admin/services/hd_idle"' feeds/luci/applications/luci-app-hd-idle/root/usr/share/luci/menu.d/luci-app-hd-idle.json; then
    echo "diy-part2: hd-idle moved to Services"
  else
    echo "diy-part2: WARNING: hd-idle menu move failed"
  fi
else
  echo "diy-part2: hd-idle not in config, skip"
fi
if [ -f feeds/luci/applications/luci-app-p910nd/root/usr/share/luci/menu.d/luci-app-p910nd.json ]; then
  sed -i 's|"admin/nas/p910nd"|"admin/services/p910nd"|' feeds/luci/applications/luci-app-p910nd/root/usr/share/luci/menu.d/luci-app-p910nd.json
  if grep -q '"admin/services/p910nd"' feeds/luci/applications/luci-app-p910nd/root/usr/share/luci/menu.d/luci-app-p910nd.json; then
    echo "diy-part2: p910nd moved to Services"
  else
    echo "diy-part2: WARNING: p910nd menu move failed"
  fi
else
  echo "diy-part2: p910nd not in config, skip"
fi

# 2026-11-18: 无线默认关闭（标准版 #5 实测：99-n60pro-defaults 没关掉无线）。
# 根因：mt_wifi 的 detect_mtwifi() 生成的 wifi-device 节区名是 l1util 给的
# MT7986_1_1 / MT7986_1_2，不是 radio0/radio1；99 脚本里 radio0/radio1 的
# uci set 静默失败（uci -q），所以无线一直开着。
# 双保险：① 这里让 detect 生成的配置天生就是 disabled=1；
# ② 99-n60pro-defaults 改成遍历全部 wifi-device 节区关掉（见该文件）。
# 注意：mtwifi.sh 在源码树 package/mtk/applications/mtwifi-cfg/files/ 下，不是 feed。
if grep -q 'set wireless.${dev}.serialize=1' package/mtk/applications/mtwifi-cfg/files/mtwifi.sh; then
  sed -i 's|set wireless.${dev}.serialize=1|set wireless.${dev}.serialize=1\n\t\t\t\t\tset wireless.${dev}.disabled=1|' package/mtk/applications/mtwifi-cfg/files/mtwifi.sh
  if grep -q 'set wireless.${dev}.disabled=1' package/mtk/applications/mtwifi-cfg/files/mtwifi.sh; then
    echo "diy-part2: mtwifi detect now generates disabled radios"
  else
    echo "diy-part2: WARNING: mtwifi disabled patch did not apply"
  fi
else
  echo "diy-part2: WARNING: mtwifi.sh anchor not found, wireless detect not patched"
fi

# 2026-12-09 v3 补丁2（用户定：补 LuCI JS，进 run #7）：
# luci-app-adblock-fast 1.2.4-r4（openwrt/luci openwrt-24.10）在 LuCI 里点“保存并应用”
# 开每周自动更新时报 "Failed to update cron schedule."，刷新后仍是禁用。
# 实测：cron 服务在运行、/etc/crontabs/root 可写、UCI 无 cron 字段（属正常，auto_update_*
# 是虚拟字段、不写 UCI，crontab 才是唯一来源）、init 脚本不管 cron；论坛同款报错。
# 上游 overview.js handleSaveApply 的写法是先 ui.changes.apply() 再
# self.collectSchedule(map)，apply 后 map 已重渲染、读回的是改前默认值，
# syncCron 拿到的就是错的 schedule（论坛补丁思路，作者自述未必是完整修法，
# 故这里只做最小改动：保存前先抓 schedule，RPC 参数其余不动，不改后端）。
# 补丁用 python3 做锚点校验：两个锚点各须恰好出现 1 次，否则报错停编，
# 不出“声称已修、实际未修”的固件。build.yml 另有门禁复核。
ADB_JS="feeds/luci/applications/luci-app-adblock-fast/htdocs/luci-static/resources/view/adblock-fast/overview.js"
if [ ! -f "$ADB_JS" ]; then
  echo "diy-part2: ERROR: adblock-fast overview.js missing ($ADB_JS)"
  exit 1
fi
python3 - "$ADB_JS" <<'PYEOF'
import re, sys
path = sys.argv[1]
src = open(path, encoding='utf-8').read()
if 'n60pro-adbf-cron-fix' in src:
    print('diy-part2: adblock-fast overview.js already patched, skip')
    sys.exit(0)
m = re.search(r'^(\s*)var self = this, map = this\._map;\s*$', src, re.M)
if not m:
    print('diy-part2: ERROR: handleSaveApply anchor not found in overview.js')
    sys.exit(1)
indent = m.group(1)
src = src[:m.end()] + '\n' + indent + '// n60pro-adbf-cron-fix: capture schedule BEFORE ui.changes.apply(),\n' + indent + '// otherwise collectSchedule() reads back pre-edit defaults.\n' + indent + 'var schedule = self.collectSchedule(map);' + src[m.end():]
old = 'adb.syncCron(pkg.Name, null, self.collectSchedule(map))'
if src.count(old) != 1:
    print('diy-part2: ERROR: syncCron anchor count != 1 in overview.js: %d' % src.count(old))
    sys.exit(1)
src = src.replace(old, 'adb.syncCron(pkg.Name, null, schedule)')
open(path, 'w', encoding='utf-8').write(src)
print('diy-part2: adblock-fast overview.js patched (capture schedule before apply)')
PYEOF
if grep -q 'n60pro-adbf-cron-fix' "$ADB_JS" && grep -q 'adb.syncCron(pkg.Name, null, schedule)' "$ADB_JS"; then
  echo "diy-part2: adblock-fast cron fix verified in overview.js"
else
  echo "diy-part2: ERROR: adblock-fast cron fix verification failed"
  exit 1
fi

# 上游 INCLUDE_CORE 的 Makefile 转义 bug 修复（2026-12-13 run #13 实测）：
# Build/Compile 里 $$CORE_ARCH 经 package.mk 二次展开被吃成 ORE_ARCH，
# 下载 URL 变成 clash-ORE_ARCH.tar.gz 404。补一层转义 $$$$ 后恢复。
OC_MK="feeds/openclash/luci-app-openclash/Makefile"
if [ -f "$OC_MK" ] && grep -q '\$\$CORE_ARCH' "$OC_MK"; then
  sed -i 's/\$\$CORE_ARCH/$$$$CORE_ARCH/g' "$OC_MK"
  echo "diy-part2: patched OpenClash Makefile CORE_ARCH escaping"
fi

# === 2026-12-14 batch: dual-core default Smart + Zashboard removal ===
# Item 2 (2026-12-22 revised): firmware default clash_meta is the Meta
# build (stability first after the 12-22 OOM); Smart ships as offline
# backup. LuCI buttons (n60pro-core-switch) switch between them.
#   clash_meta      = Meta gaf0c8cd (default, smart_enable=0)
#   clash_meta_meta = Meta gaf0c8cd (switch-back source)
#   clash_smart     = Smart gdaf3ad0 (offline backup)
# files/ overlay is applied after packages in prepare_rootfs, so the
# files/ clash_meta wins over the INCLUDE_CORE package copy.
META_URL="https://raw.githubusercontent.com/vernesong/OpenClash/${META_PIN}/dev/meta/clash-linux-arm64.tar.gz"
META_TGZ="/tmp/clash-meta-linux-arm64.tar.gz"
echo "diy-part2: downloading Meta core (pinned ${META_PIN}) ..."
curl -fsSL --connect-timeout 30 --retry 3 -o "${META_TGZ}" "${META_URL}" || { echo "diy-part2: ERROR: Meta core download failed (${META_URL})"; exit 1; }
mkdir -p /tmp/clash-meta-extract
tar -xzf "${META_TGZ}" -C /tmp/clash-meta-extract clash || { echo "diy-part2: ERROR: Meta core untar failed"; exit 1; }
install -m 0755 /tmp/clash-meta-extract/clash files/etc/openclash/core/clash_meta_meta || { echo "diy-part2: ERROR: clash_meta_meta install failed"; exit 1; }
install -m 0755 files/etc/openclash/core/clash_meta_meta files/etc/openclash/core/clash_meta || { echo "diy-part2: ERROR: clash_meta (Meta) install failed"; exit 1; }
for _core in clash_meta clash_smart clash_meta_meta; do
  if [ ! -x "files/etc/openclash/core/$_core" ] || [ "$(stat -c %s "files/etc/openclash/core/$_core")" -lt 10000000 ]; then
    echo "diy-part2: ERROR: $_core missing or suspiciously small"
    exit 1
  fi
done
if ! cmp -s files/etc/openclash/core/clash_meta files/etc/openclash/core/clash_meta_meta; then
  echo "diy-part2: ERROR: clash_meta is not the Meta build (cmp clash_meta_meta failed)"
  exit 1
fi
if [ "$(sha256sum files/etc/openclash/core/clash_meta_meta | awk '{print $1}')" != "$META_SHA256" ]; then
  echo "diy-part2: ERROR: clash_meta_meta sha256 != pinned gaf0c8cd"; exit 1
fi
echo "diy-part2: cores installed pinned: clash_meta=Meta gaf0c8cd, clash_meta_meta=Meta, clash_smart=Smart gdaf3ad0"
rm -rf "${META_TGZ}" /tmp/clash-meta-extract

# Item 5 (2026-12-14 user decision): panel simplification, keep only
# Metacubexd, remove Zashboard UI (~4.34 MiB) and its buttons so no dead
# link remains. Anchor-checked: any missing anchor stops the build.
OC_PKG="feeds/openclash/luci-app-openclash"
if [ ! -d "$OC_PKG/root/usr/share/openclash/ui/zashboard" ] || [ ! -d "$OC_PKG/root/usr/share/openclash/ui/metacubexd" ]; then
  echo "diy-part2: ERROR: openclash ui dirs not found under $OC_PKG (zashboard/metacubexd)"
  exit 1
fi
rm -rf "$OC_PKG/root/usr/share/openclash/ui/zashboard"
python3 - "$OC_PKG" <<'PYEOF'
import re, sys
pkg = sys.argv[1]
def patch(path, pairs):
    src = open(path, encoding='utf-8').read()
    if 'n60pro-zashboard-removed' in src:
        print('diy-part2: already patched, skip', path); return
    for old, new in pairs:
        if src.count(old) != 1:
            print('diy-part2: ERROR: anchor count != 1 in %s: %r (%d)' % (path, old[:60], src.count(old)))
            sys.exit(1)
        src = src.replace(old, new)
    open(path, 'w', encoding='utf-8').write(src)
    print('diy-part2: patched', path)
# settings.lua: drop the Zashboard DummyValue block
patch(pkg + '/luasrc/model/cbi/openclash/settings.lua', [(
    'o = s:taboption("dashboard", DummyValue, "Zashboard", translate("Update Zashboard Version"))\no.template="openclash/switch_dashboard"\no.rawhtml = true\n',
    '-- n60pro-zashboard-removed (2026-12-14): Zashboard UI not shipped, Metacubexd only\n')])
# status.htm: drop the _webz button
src = open(pkg + '/luasrc/view/openclash/status.htm', encoding='utf-8').read()
m = re.findall(r'.*id="_webz".*\n', src)
if len(m) != 1:
    print('diy-part2: ERROR: _webz button anchor count != 1 in status.htm:', len(m)); sys.exit(1)
src = src.replace(m[0], '<!-- n60pro-zashboard-removed -->\n')
open(pkg + '/luasrc/view/openclash/status.htm', 'w', encoding='utf-8').write(src)
print('diy-part2: patched status.htm')
# status.js: drop webz cache/content/hidden handling, fix fallback panel
js = pkg + '/root/www/luci-static/resources/openclash/js/status.js'
src = open(js, encoding='utf-8').read()
if 'n60pro-zashboard-removed' not in src:
    for pat in [r".*webz: document\.getElementById\('_webz'\),\n",
                r".*var webzContent =.*\n.*updates\.push\(\{element: DOMCache\.webz.*\n",
                r".*if \(!status\.zashboard\) \{\n.*DOMCache\.webz\.classList\.add\('hidden'\);\n.*\}\n"]:
        m = re.findall(pat, src)
        if len(m) != 1:
            print('diy-part2: ERROR: status.js anchor count != 1:', pat[:50], len(m)); sys.exit(1)
        src = src.replace(m[0], '')
    if src.count("'/ui/zashboard/#/'") != 2:
        print('diy-part2: ERROR: status.js zashboard fallback count != 2'); sys.exit(1)
    src = src.replace("'/ui/zashboard/#/'", "'/ui/metacubexd/#/'")
    src = '// n60pro-zashboard-removed (2026-12-14)\n' + src
    open(js, 'w', encoding='utf-8').write(src)
    print('diy-part2: patched status.js')
PYEOF
if [ -e "$OC_PKG/root/usr/share/openclash/ui/zashboard" ]; then
  echo "diy-part2: ERROR: zashboard UI still present after removal"
  exit 1
fi
echo "diy-part2: Zashboard removed, Metacubexd only"

# Item 10 (2026-12-27 user decision): Metacubexd upgrade prompts off.
# Kernel/panel updates only via firmware pinning, so the panel's GitHub
# release check (blue dot + changelog popup) is noise. The two check
# functions are removed outright (replaced by constant stubs, no GitHub
# request, no repo URL left in either shipped index bundle); call sites
# and UI stay untouched so panel behaviour is otherwise identical. Also drop the PWA service worker: precache revisions are null
# (URL-keyed), so a patched bundle under the same hashed name could be
# served stale from cache; without SW the panel always loads fresh from
# the router and cannot get stuck on a cached shell. Anchor-checked,
# any drift stops the build instead of shipping a broken panel.
python3 - "$OC_PKG" <<'PYEOF'
import glob, os, sys
pkg = sys.argv[1]
ui = pkg + '/root/usr/share/openclash/ui/metacubexd'
# 1) index.html: remove SW registration script tag (anchor count == 1)
idx = ui + '/index.html'
src = open(idx, encoding='utf-8').read()
tag = '<script id="vite-plugin-pwa:register-sw" src="./registerSW.js"></script>'
if 'n60pro-no-update-prompt' not in src:
    if src.count(tag) != 1:
        print('diy-part2: ERROR: registerSW tag anchor count != 1 in index.html'); sys.exit(1)
    src = src.replace(tag, '<!-- n60pro-no-update-prompt: service worker removed -->')
    open(idx, 'w', encoding='utf-8').write(src)
    print('diy-part2: patched metacubexd index.html (no SW)')
# 2) drop SW files so no stale precache can be registered
for f in glob.glob(ui + '/sw.js') + glob.glob(ui + '/workbox-*.js') + glob.glob(ui + '/registerSW.js'):
    os.remove(f); print('diy-part2: removed', os.path.basename(f))
# 3) force update-check result to false in every index bundle that
#    contains the GitHub release check (active + duplicate bundle)
patterns = [
    # active bundle: panel + kernel check functions -> constant stubs
    ('jI=async e=>{const t="https://api.github.com/repos/MetaCubeX/metacubexd",{tag_name:n}=await Js.get(`${t}/releases/latest`).json();return n!==e}',
     'jI=async e=>!1'),
    ('HI=async e=>{const t="https://api.github.com/repos/MetaCubeX/mihomo",n=/(alpha|beta|meta)-?(\\w+)/.exec(e);if(!n)return!1;const i=async c=>{const{assets:u}=await Js.get(`${t}${c}`).json();return!u.some(({name:h})=>h.includes(a))},o=n[1],a=n[2];return o==="meta"?await i("/releases/latest"):o==="alpha"?await i("/releases/tags/Prerelease-Alpha"):!1}',
     'HI=async e=>!1'),
    # duplicate bundle: same functions, changelog-returning shape
    ('db=async e=>{let{tag_name:t,body:n}=await Qb().get(`repos/MetaCubeX/metacubexd/releases/latest`).json();return{isUpdateAvailable:t!==e,changelog:n}}',
     'db=async e=>({isUpdateAvailable:!1,changelog:""})'),
    ('fb=async e=>{let t=Qb(),n=/(alpha|beta|meta)-?(\\w+)/.exec(e);if(!n)return{isUpdateAvailable:!1};let r=async e=>{let{assets:n,body:r}=await t.get(`repos/MetaCubeX/mihomo/${e}`).json();return{isUpdateAvailable:!n.some(({name:e})=>e.includes(a)),changelog:r}},i=n[1],a=n[2];return i===`meta`?await r(`releases/latest`):i===`alpha`?await r(`releases/tags/Prerelease-Alpha`):{isUpdateAvailable:!1}}',
     'fb=async e=>({isUpdateAvailable:!1,changelog:""})'),
]
patched = 0
for path in sorted(glob.glob(ui + '/assets/index-*.js')):
    src = open(path, encoding='utf-8').read()
    if 'n60pro-no-update-prompt' in src:
        patched += 1
        continue
    if 'MetaCubeX/metacubexd' not in src:
        continue
    hits = [(o, n) for o, n in patterns if src.count(o) == 1]
    if len(hits) != 2:
        print('diy-part2: ERROR: update-check anchors != 2 in', path, [o for o, _ in hits]); sys.exit(1)
    for old, new in hits:
        src = src.replace(old, new)
    if 'MetaCubeX/metacubexd' in src or 'MetaCubeX/mihomo' in src:
        print('diy-part2: ERROR: update-check URL remains in', path); sys.exit(1)
    src = '/*n60pro-no-update-prompt*/' + src
    open(path, 'w', encoding='utf-8').write(src)
    patched += 1
    print('diy-part2: patched update check in', os.path.basename(path))
if patched == 0:
    print('diy-part2: ERROR: no metacubexd bundle patched'); sys.exit(1)
PYEOF
if [ -e "$OC_PKG/root/usr/share/openclash/ui/metacubexd/sw.js" ]; then
  echo "diy-part2: ERROR: metacubexd sw.js still present"
  exit 1
fi
echo "diy-part2: Metacubexd upgrade prompt disabled, SW removed"

# Item 9 (2026-12-14 user decision): plugin log page replay. Upstream
# controller returns FINISHED on page-load probe unless a start script is
# running, and clears the start log after a watched run, so the LuCI
# plugin-log tab is always blank afterwards. Remove both guards so the
# page replays the last start log. Anchor-checked, missing anchor stops.
python3 - "$OC_PKG" <<'PYEOF'
import re, sys
pkg = sys.argv[1]
path = pkg + '/luasrc/controller/openclash.lua'
src = open(path, encoding='utf-8').read()
if 'n60pro-startlog-replay' in src:
    print('diy-part2: startlog replay already patched, skip')
else:
    pat1 = re.compile(r'\t\t-- the log is append-only[^\n]*\n\t\t-- only while[^\n]*\n\t\tif HTTP\.formvalue\("probe"\) == "1" and not \w+\([^)]*\) then\n(?:.*\n)*?\t\tend\n')
    if len(pat1.findall(src)) != 1:
        print('diy-part2: ERROR: startlog probe anchor count != 1'); sys.exit(1)
    src = pat1.sub('\t\t-- n60pro-startlog-replay (2026-12-14): page load replays last start log\n', src)
    pat2 = re.compile(r'\t-- clear the log once[^\n]*\n\t-- [^\n]*\n\tif patterns and finished[^\n]*then\n(?:.*\n)*?\tend\n')
    if len(pat2.findall(src)) != 1:
        print('diy-part2: ERROR: startlog clear anchor count != 1'); sys.exit(1)
    src = pat2.sub('\t-- n60pro-startlog-replay: keep start log for later page-load replay\n', src)
    open(path, 'w', encoding='utf-8').write(src)
    print('diy-part2: patched controller/openclash.lua (startlog replay)')
PYEOF
echo "diy-part2: plugin log page replay enabled"

# === 2026-12-22 batch: no online update (user decision) ===
# Kernel/plugin updates only via firmware. Stub the three download scripts
# in the package source (GEO scripts untouched, GEO auto-update retained)
# and remove the LuCI check-update entry. Anchor-checked, stop on drift.
for _f in openclash_core.sh openclash_update.sh openclash_download_dashboard.sh; do
  _p="$OC_PKG/root/usr/share/openclash/$_f"
  if [ ! -f "$_p" ]; then echo "diy-part2: ERROR: $_f missing in package"; exit 1; fi
  cat > "$_p" <<'STUBEOF'
#!/bin/sh
# n60pro-no-online-update (2026-12-22): kernel/plugin online update disabled,
# update via firmware only. GEO data update is a separate script, unaffected.
logger -t openclash "online update disabled by policy, use firmware upgrade"
echo "Online update disabled. Use firmware upgrade."
exit 1
STUBEOF
  chmod +x "$_p"
done
python3 - "$OC_PKG" <<'PYEOF' || exit 1
import re, sys
pkg = sys.argv[1]
src = open(pkg + '/luasrc/view/openclash/status.htm', encoding='utf-8').read()
m = re.findall(r'.*id="_one_key_update_btn".*\n', src)
if len(m) != 1:
    print('diy-part2: ERROR: _one_key_update_btn anchor count != 1 in status.htm:', len(m)); sys.exit(1)
src = src.replace(m[0], '<!-- n60pro-no-online-update -->\n')
open(pkg + '/luasrc/view/openclash/status.htm', 'w', encoding='utf-8').write(src)
js = pkg + '/root/www/luci-static/resources/openclash/js/status.js'
src = open(js, encoding='utf-8').read()
for pat in [r".*one_key_update: document\.getElementById\('_one_key_update_btn'\),\n",
            r".*var oneKeyUpdateContent =.*\n.*updates\.push\(\{element: document\.getElementById\('_one_key_update_btn'\).*\n"]:
    m = re.findall(pat, src)
    if len(m) != 1:
        print('diy-part2: ERROR: status.js one-key-update anchor count != 1:', pat[:50], len(m)); sys.exit(1)
    src = src.replace(m[0], '')
src = '// n60pro-no-online-update (2026-12-22)\n' + src
open(js, 'w', encoding='utf-8').write(src)
print('diy-part2: check-update entry removed, update scripts stubbed')
PYEOF
# 2026-12-22 user decision, expanded: delete ALL kernel/plugin online-update
# UI and config (GEO/Chnroute auto-update, subscription and rules update
# stay). Removes: Version Update tab + update popup template/js, dashboard
# update options, LightGBM auto-update/model-update options, controller
# update routes, status-page latest-version check. Scripts already stubbed
# above; this makes the feature unreachable from LuCI at all.
rm -f "$OC_PKG/luasrc/view/openclash/update.htm" \
      "$OC_PKG/luasrc/view/openclash/switch_dashboard.htm" \
      "$OC_PKG/root/www/luci-static/resources/openclash/js/update.js"
python3 - "$OC_PKG" <<'PYEOF' || exit 1
import re, sys
pkg = sys.argv[1]
def load(rel):
    return open(pkg + rel, encoding='utf-8').read()
def save(rel, src):
    open(pkg + rel, 'w', encoding='utf-8').write(src)
def drop(rel, patterns):
    src = load(rel)
    for pat in patterns:
        want = 2 if 'Check Update' in pat and 'title' in pat else 1
        m = re.findall(pat, src, re.S)
        if len(m) != want:
            print('diy-part2: ERROR: anchor count != %d in %s: %s (%d)' % (want, rel, pat[:60], len(m))); sys.exit(1)
        src = re.sub(pat, '', src, count=want, flags=re.S)
    save(rel, src)
    print('diy-part2: pruned', rel)
# settings.lua: Version Update tab + panel, dashboard update options
# (Zashboard option already removed by the panel patch above)
drop('/luasrc/model/cbi/openclash/settings.lua', [
    r's:tab\("version_update", translate\("Version Update"\)\)\n',
    r'---- version update\nversion_update_panel = s:taboption\("version_update", DummyValue, "", nil\)\nversion_update_panel\.template = "openclash/update"\nversion_update_panel\.version_tab = true\n\n',
    r'o = s:taboption\("dashboard", DummyValue, "Dashboard", translate\("Switch\(Update\) Dashboard Version"\)\)\no\.template="openclash/switch_dashboard"\no\.rawhtml = true\n\n',
    r'o = s:taboption\("dashboard", DummyValue, "Yacd", translate\("Switch\(Update\) Yacd Version"\)\)\no\.template="openclash/switch_dashboard"\no\.rawhtml = true\n\n',
    r'o = s:taboption\("dashboard", DummyValue, "Metacubexd", translate\("Update Metacubexd Version"\)\)\no\.template="openclash/switch_dashboard"\no\.rawhtml = true\n\n',
])
# client.lua: update popup template appended to overview page
# NOTE: [^\n]* anchors only; drop() runs with re.S, a bare .* here
# greedily swallowed the whole file in run #25 (0-byte client.lua,
# blank status page). Gate below asserts the status mount survives.
drop('/luasrc/model/cbi/openclash/client.lua', [
    r'[^\n]*Template\("openclash/update"\)[^\n]*\n',
])
_src = load('/luasrc/model/cbi/openclash/client.lua')
if len(_src) < 200 or 'openclash/status' not in _src:
    print('diy-part2: ERROR: client.lua damaged after prune, len=%d' % len(_src)); sys.exit(1)
print('diy-part2: client.lua intact, len=%d' % len(_src))
# controller: update routes unreachable (check_core kept: read-only status)
src = load('/luasrc/controller/openclash.lua')
for route in ['save_corever_branch','update','last_version','opupdate','coreupdate',
              'remove_all_core','one_key_update','one_key_update_check',
              'core_download','version_history','addr_info','save_github_address_mod','switch_dashboard','delete_dashboard']:
    pat = r'\tentry\(\{"admin", "services", "openclash", "' + route + r'"\}.*\n'
    m = re.findall(pat, src)
    if len(m) != 1:
        print('diy-part2: ERROR: controller route anchor != 1:', route, len(m)); sys.exit(1)
    src = re.sub(pat, '', src, count=1)
save('/luasrc/controller/openclash.lua', src)
print('diy-part2: pruned controller update routes')
# status.js: popup loader, one-key handler, latest-version check
drop('/root/www/luci-static/resources/openclash/js/status.js', [
    r'    // The update popup is rendered by update\.htm.*?\n    \}\);\n\n(?=    var b_flush_dns_cache)',
    r'            checkLatestVersions\(\);\n',
    r'        function checkLatestVersions\(\) \{.*?\n        \}\n',
    r"[^\n]*\.title = '<%:Check Update%>';\n",
])
# config-overwrite.lua: LightGBM auto-update + model update options
src = load('/luasrc/model/cbi/openclash/config-overwrite.lua')
start = src.index('o = s:taboption("smart", Flag, "lgbm_auto_update"')
end_marker = 'o = s:taboption("smart", DummyValue, "flush_smart_cache"'
end = src.index(end_marker)
src = src[:start] + '-- n60pro-no-online-update: LightGBM auto-update/model update removed\n\n' + src[end:]
save('/luasrc/model/cbi/openclash/config-overwrite.lua', src)
print('diy-part2: pruned LightGBM update options')
PYEOF
for _f in "$OC_PKG/luasrc/view/openclash/update.htm" "$OC_PKG/root/www/luci-static/resources/openclash/js/update.js"; do
  if [ -e "$_f" ]; then echo "diy-part2: ERROR: $_f still present"; exit 1; fi
done
echo "diy-part2: no-online-update done (GEO untouched)"
# n60pro-core-switch (2026-12-22): LuCI visual Meta/Smart offline switch.
# Buttons at top of Overwrite Settings > Smart Settings; backend script
# /usr/bin/n60pro-core-switch.sh ships via files/ overlay. No network.
python3 - "$OC_PKG" <<'PYEOF' || exit 1
import sys
pkg = sys.argv[1]
rel = '/luasrc/model/cbi/openclash/config-overwrite.lua'
src = open(pkg + rel, encoding='utf-8').read()
anchor = 'o = s:taboption("smart", Flag, "auto_smart_switch"'
if src.count(anchor) != 1:
    print('diy-part2: ERROR: auto_smart_switch anchor != 1'); sys.exit(1)
buttons = '''-- n60pro-core-switch: offline Meta/Smart kernel switch (firmware binaries)
o = s:taboption("smart", DummyValue, "n60pro_core_current", translate("Current Core"))
o.rawhtml = true
o.cfgvalue = function()
	local v = SYS.exec("/etc/openclash/core/clash_meta -v 2>/dev/null | head -n 1")
	return "<b>" .. (v ~= "" and v or "unknown") .. "</b>"
end

o = s:taboption("smart", Button, translate("Switch to Meta Core"))
o.description = translate("Offline switch to the firmware Meta core, Smart group off, OpenClash restarts")
o.inputtitle = translate("Switch to Meta")
o.inputstyle = "apply"
o.write = function()
	SYS.call("/usr/bin/n60pro-core-switch.sh meta >/dev/null 2>&1 &")
	HTTP.redirect(DISP.build_url("admin", "services", "openclash"))
end

o = s:taboption("smart", Button, translate("Switch to Smart Core"))
o.description = translate("Offline switch to the firmware Smart core, Smart group on, OpenClash restarts")
o.inputtitle = translate("Switch to Smart")
o.inputstyle = "apply"
o.write = function()
	SYS.call("/usr/bin/n60pro-core-switch.sh smart >/dev/null 2>&1 &")
	HTTP.redirect(DISP.build_url("admin", "services", "openclash"))
end

'''
src = src.replace(anchor, buttons + anchor, 1)
open(pkg + rel, 'w', encoding='utf-8').write(src)
print('diy-part2: core-switch buttons added')
PYEOF
echo "diy-part2: core-switch UI done"

# === 2026-12-30: firewall reload rate limit (user decision) ===
# Incident 2026-12-30 17:35-18:34: IPv6 prefix went stale, then OpenClash
# firewall reload looped ~51 times at ~76s period (procd lock queue).
# Upstream brake (MAX_RELOAD=10 within 300s, counted from the log) never
# trips on a slow loop and log rotation erases the count. Add a state-file
# limiter to the firewall branch only: skip if last reload <120s ago or
# already 3 reloads within 30min. manual/dns-switch/revert/restore exempt.
# Hot-patched and verified on the router 2026-12-30 19:46 (first reload
# allowed, second skipped By Rate Limit, core PID unchanged); this bakes
# the same logic into firmware. Anchor-checked, stop on drift.
OC_INIT="$OC_PKG/root/etc/init.d/openclash"
if [ ! -f "$OC_INIT" ]; then
  echo "diy-part2: ERROR: openclash init script missing ($OC_INIT)"
  exit 1
fi
python3 - "$OC_INIT" <<'PYEOF' || exit 1
import sys
path = sys.argv[1]
src = open(path, encoding='utf-8').read()
if 'n60pro-reload-rate-limit' in src:
    print('diy-part2: reload rate limit already patched, skip')
    sys.exit(0)
anchor = '      NOW_TS=$(date +%s)\n'
if src.count(anchor) != 1:
    print('diy-part2: ERROR: NOW_TS anchor count != 1 in init.d/openclash:', src.count(anchor))
    sys.exit(1)
snippet = '''       # n60pro-reload-rate-limit (2026-12-30): state-file based, manual exempt
       OC_RELOAD_STATE="/tmp/openclash_reload.state"
       OC_RELOAD_COUNT_30M=0
       OC_RELOAD_LAST_TS=0
       if [ -f "$OC_RELOAD_STATE" ]; then
          while read -r OC_TS; do
             case "$OC_TS" in ''|*[!0-9]*) continue ;; esac
             [ $((NOW_TS - OC_TS)) -le 1800 ] && OC_RELOAD_COUNT_30M=$((OC_RELOAD_COUNT_30M + 1))
             [ "$OC_TS" -gt "$OC_RELOAD_LAST_TS" ] && OC_RELOAD_LAST_TS=$OC_TS
          done < "$OC_RELOAD_STATE"
       fi
       if { [ "$OC_RELOAD_LAST_TS" -gt 0 ] && [ $((NOW_TS - OC_RELOAD_LAST_TS)) -lt 120 ]; } || [ "$OC_RELOAD_COUNT_30M" -ge 3 ]; then
          LOG_OUT "Skip Reload OpenClash Firewall Rules By Rate Limit (last=$OC_RELOAD_LAST_TS count30m=$OC_RELOAD_COUNT_30M)..."
          exit 0
       fi
       { [ -f "$OC_RELOAD_STATE" ] && awk -v now="$NOW_TS" '$1 ~ /^[0-9]+$/ && now - $1 <= 1800' "$OC_RELOAD_STATE"; echo "$NOW_TS"; } > "$OC_RELOAD_STATE.tmp" && mv "$OC_RELOAD_STATE.tmp" "$OC_RELOAD_STATE"
'''
src = src.replace(anchor, anchor + snippet, 1)
open(path, 'w', encoding='utf-8').write(src)
print('diy-part2: patched init.d/openclash (reload rate limit)')
PYEOF
sh -n "$OC_INIT" || { echo "diy-part2: ERROR: patched init.d/openclash syntax check failed"; exit 1; }
grep -q 'n60pro-reload-rate-limit' "$OC_INIT" || { echo "diy-part2: ERROR: reload rate limit marker missing after patch"; exit 1; }
echo "diy-part2: firewall reload rate limit done"
