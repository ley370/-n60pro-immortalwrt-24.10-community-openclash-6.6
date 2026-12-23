#!/bin/sh
# n60pro-clash-guard (2026-12-23 v2): RSS guard for clash on 512MB RAM.
# Baseline RSS 70-140MB; OOM kills at 203-268MB and swap thrashing then
# drags the whole router into watchdog reboot.
# v2 logic (after 2026-12-23 incident: RSS 297MB -> restart -> 239MB ->
# old logic stopped OpenClash, proxy down 4min while MemAvailable was
# still healthy): on RSS breach restart OpenClash first (max 3 restarts
# per hour); stop OpenClash only when MemAvailable is critical
# (<60MiB) or the hourly restart cap is exhausted.
# Cron: */2 * * * * /usr/bin/n60pro-clash-guard.sh
THRESH_KB="${N60PRO_GUARD_THRESH_KB:-179200}"
MEM_CRITICAL_KB="${N60PRO_GUARD_MEM_CRITICAL_KB:-61440}"
MAX_RESTARTS_HOUR="${N60PRO_GUARD_MAX_RESTARTS_HOUR:-3}"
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
if [ -n "${N60PRO_GUARD_MEMAVAIL_KB:-}" ]; then
  MEMAVAIL="$N60PRO_GUARD_MEMAVAIL_KB"
else
  MEMAVAIL=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null)
fi
case "$MEMAVAIL" in ''|*[!0-9]*) MEMAVAIL=0 ;; esac
NOW=$(date +%s)
# Prune restart timestamps older than 1h, count the rest.
RECENT=""
COUNT=0
if [ -f "$STATE" ]; then
  for TS in $(cat "$STATE" 2>/dev/null); do
    case "$TS" in ''|*[!0-9]*) continue ;; esac
    if [ $((NOW - TS)) -lt 3600 ]; then
      RECENT="$RECENT $TS"
      COUNT=$((COUNT + 1))
    fi
  done
fi
if [ "$MEMAVAIL" -lt "$MEM_CRITICAL_KB" ]; then
  logger -t n60pro-clash-guard "clash RSS ${RSS}kB >= ${THRESH_KB}kB and MemAvailable ${MEMAVAIL}kB < ${MEM_CRITICAL_KB}kB, stopping OpenClash to protect router"
  $STOP_CMD
elif [ "$COUNT" -ge "$MAX_RESTARTS_HOUR" ]; then
  logger -t n60pro-clash-guard "clash RSS ${RSS}kB >= ${THRESH_KB}kB after $COUNT restarts within 1h, stopping OpenClash to protect router"
  $STOP_CMD
else
  echo "$RECENT $NOW" > "$STATE"
  logger -t n60pro-clash-guard "clash RSS ${RSS}kB >= ${THRESH_KB}kB, MemAvailable ${MEMAVAIL}kB healthy, restarting OpenClash (restart $((COUNT + 1))/$MAX_RESTARTS_HOUR within 1h)"
  $RESTART_CMD
fi
exit 0
