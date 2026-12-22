#!/bin/sh
# n60pro-clash-guard (2026-12-22): RSS guard for clash on 512MB RAM.
# Baseline RSS 70-110MB; OOM kills at 203-268MB and swap thrashing then
# drags the whole router into watchdog reboot. Restart OpenClash only at
# 175MiB; a second breach within 1h stops OpenClash instead (LAN/direct
# keep working, proxy waits for manual start or the daily 04:00 restart).
# Cron: */2 * * * * /usr/bin/n60pro-clash-guard.sh
THRESH_KB="${N60PRO_GUARD_THRESH_KB:-179200}"
STATE="${N60PRO_GUARD_STATE:-/tmp/n60pro-clash-guard.state}"
RESTART_CMD="${N60PRO_GUARD_RESTART_CMD:-/etc/init.d/openclash restart}"
STOP_CMD="${N60PRO_GUARD_STOP_CMD:-/etc/init.d/openclash stop}"
if [ -n "${N60PRO_GUARD_RSS_KB:-}" ]; then
  RSS="$N60PRO_GUARD_RSS_KB"
else
  PID=$(pidof clash 2>/dev/null | awk '{print $1}')
  [ -n "$PID" ] || exit 0
  RSS=$(awk '/^VmRSS:/{print $2}' "/proc/$PID/status" 2>/dev/null)
fi
[ -n "$RSS" ] || exit 0
[ "$RSS" -lt "$THRESH_KB" ] && exit 0
NOW=$(date +%s)
LAST=0
[ -f "$STATE" ] && LAST=$(cat "$STATE" 2>/dev/null)
case "$LAST" in ''|*[!0-9]*) LAST=0 ;; esac
if [ $((NOW - LAST)) -lt 3600 ]; then
  logger -t n60pro-clash-guard "clash RSS ${RSS}kB >= ${THRESH_KB}kB again within 1h, stopping OpenClash to protect router"
  $STOP_CMD
else
  echo "$NOW" > "$STATE"
  logger -t n60pro-clash-guard "clash RSS ${RSS}kB >= ${THRESH_KB}kB, restarting OpenClash"
  $RESTART_CMD
fi
exit 0
