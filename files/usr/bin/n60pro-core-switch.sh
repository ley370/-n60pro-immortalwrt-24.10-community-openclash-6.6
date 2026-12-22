#!/bin/sh
# n60pro-core-switch: offline Meta/Smart kernel switch for LuCI buttons.
# Usage: n60pro-core-switch.sh meta|smart
# Source binaries ship in firmware: clash_meta_meta (Meta), clash_smart
# (Smart). No network access. Rolls back to previous clash_meta on failure.
set -u
MODE="${1:-}"
CORE_DIR="${N60PRO_CORE_DIR:-/etc/openclash/core}"
UCI="${N60PRO_UCI:-uci}"
INIT="${N60PRO_INIT:-/etc/init.d/openclash}"
LOG_TAG="n60pro-core-switch"
case "$MODE" in
  meta)  SRC="$CORE_DIR/clash_meta_meta"; SMART=0; CORE_TYPE="Meta" ;;
  smart) SRC="$CORE_DIR/clash_smart";     SMART=1; CORE_TYPE="Smart" ;;
  *) echo "usage: $0 meta|smart" >&2; exit 2 ;;
esac
DST="$CORE_DIR/clash_meta"
[ -x "$SRC" ] || { logger -t "$LOG_TAG" "source missing: $SRC"; echo "source missing: $SRC" >&2; exit 1; }
VER="$("$SRC" -v 2>/dev/null | head -n 1)"
case "$MODE:$VER" in
  smart:*smart*) : ;;
  meta:*smart*) logger -t "$LOG_TAG" "meta source is a Smart build: $VER"; exit 1 ;;
  meta:*) : ;;
  *) logger -t "$LOG_TAG" "smart source lacks smart marker: $VER"; exit 1 ;;
esac
exec 9>/var/lock/n60pro-core-switch.lock
flock -n 9 || { echo "switch already running" >&2; exit 1; }
BAK="/tmp/clash_meta.prev.$$"
cp -a "$DST" "$BAK" 2>/dev/null || BAK=""
"$INIT" stop >/dev/null 2>&1
sleep 2
killall clash >/dev/null 2>&1
sleep 1
if pidof clash >/dev/null 2>&1; then
  logger -t "$LOG_TAG" "clash still running, abort switch to $MODE"
  "$INIT" start >/dev/null 2>&1 &
  exit 1
fi
cp -a "$SRC" "$DST.new" && chmod 755 "$DST.new" && mv -f "$DST.new" "$DST"
if [ $? -ne 0 ]; then
  logger -t "$LOG_TAG" "install failed, rolling back"
  [ -n "$BAK" ] && cp -a "$BAK" "$DST.new" && mv -f "$DST.new" "$DST"
  "$INIT" start >/dev/null 2>&1 &
  exit 1
fi
"$UCI" -q set openclash.config.smart_enable="$SMART"
"$UCI" -q set openclash.config.auto_smart_switch="$SMART"
"$UCI" -q set openclash.config.core_type="$CORE_TYPE"
"$UCI" -q set openclash.config.enable='1'
"$UCI" commit openclash
logger -t "$LOG_TAG" "switched to $MODE ($VER), restarting OpenClash"
"$INIT" restart >/dev/null 2>&1 &
sleep 5
if pidof clash >/dev/null 2>&1; then
  logger -t "$LOG_TAG" "switch to $MODE ok, clash running"
  rm -f "$BAK"
  exit 0
fi
logger -t "$LOG_TAG" "clash not running after switch to $MODE, rolling back"
"$INIT" stop >/dev/null 2>&1; sleep 2; killall clash >/dev/null 2>&1
if [ -n "$BAK" ]; then
  cp -a "$BAK" "$DST.new" && chmod 755 "$DST.new" && mv -f "$DST.new" "$DST"
  if [ "$MODE" = "smart" ]; then SMART=0; CORE_TYPE="Meta"; else SMART=1; CORE_TYPE="Smart"; fi
  "$UCI" -q set openclash.config.smart_enable="$SMART"
  "$UCI" -q set openclash.config.auto_smart_switch="$SMART"
  "$UCI" -q set openclash.config.core_type="$CORE_TYPE"
  "$UCI" commit openclash
fi
"$INIT" start >/dev/null 2>&1 &
rm -f "$BAK"
exit 1
