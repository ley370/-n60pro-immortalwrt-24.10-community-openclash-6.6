#!/bin/sh
# n60pro-clash-guard v2.3 (2026-12-30): RSS threshold 175->192MiB: stable-operation guard, 512MB RAM.
# v2.1 logic unchanged:
# - RSS >= 192MiB: restart OpenClash, max 3 restarts/hour.
# - Stop only if MemAvailable < 60MiB, or restart quota exhausted.
# - clash absent but openclash enable=1: self-heal start (counts in quota).
#   Manual LuCI off sets enable=0, so manual stop is respected.
# - Every run appends RSS/MemAvailable/conntrack sample for forensics.
# v2.2 additions (cf-dns-select burst postmortem):
# - Spike snapshot: RSS >= 150MiB or conntrack +1000 within one 2min
#   interval -> before any restart, aggregate nf_conntrack by source IP
#   and dst port (top 10 each) into persistent /overlay snapshot log,
#   10min cooldown, so an unknown burst self-attributes its source.
# - report mode: weekly summary of samples/guard actions/snapshots.
# Cron: */2 * * * * /usr/bin/n60pro-clash-guard.sh
#       0 9 * * 1 /usr/bin/n60pro-clash-guard.sh report >> /overlay/n60pro-guard/weekly.log 2>&1
THRESH_KB="${N60PRO_GUARD_THRESH_KB:-196608}"
MEM_CRITICAL_KB="${N60PRO_GUARD_MEM_CRITICAL_KB:-61440}"
MAX_RESTARTS="${N60PRO_GUARD_MAX_RESTARTS:-3}"
STATE="${N60PRO_GUARD_STATE:-/tmp/n60pro-clash-guard.state}"
LOG="${N60PRO_GUARD_LOG:-/tmp/n60pro-clash-guard.log}"
HIST="${N60PRO_GUARD_HIST:-/tmp/n60pro-rss-history.log}"
RESTART_CMD="${N60PRO_GUARD_RESTART_CMD:-/etc/init.d/openclash restart}"
START_CMD="${N60PRO_GUARD_START_CMD:-/etc/init.d/openclash start}"
STOP_CMD="${N60PRO_GUARD_STOP_CMD:-/etc/init.d/openclash stop}"
SNAP_RSS_KB="${N60PRO_GUARD_SNAP_RSS_KB:-153600}"
SNAP_CONN_DELTA="${N60PRO_GUARD_SNAP_CONN_DELTA:-1000}"
SNAP_DIR="${N60PRO_GUARD_SNAP_DIR:-/overlay/n60pro-guard}"
SNAP_LOG="$SNAP_DIR/snapshots.log"
PREV_FILE="${N60PRO_GUARD_PREV:-/tmp/n60pro-clash-guard.prev}"
NF_CONNTRACK="${N60PRO_GUARD_NF_CONNTRACK:-/proc/net/nf_conntrack}"
CONN_COUNT_FILE="${N60PRO_GUARD_CONN_COUNT:-/proc/sys/net/netfilter/nf_conntrack_count}"

log() {
  logger -t n60pro-clash-guard "$1" 2>/dev/null
  echo "$(date '+%F %T') $1" >> "$LOG" 2>/dev/null
  # cap log at ~200 lines
  if [ -f "$LOG" ] && [ "$(wc -l < "$LOG" 2>/dev/null)" -gt 200 ]; then
    tail -n 100 "$LOG" > "$LOG.tmp" 2>/dev/null && mv "$LOG.tmp" "$LOG"
  fi
}

snapshot() {
  # $1 = trigger reason. Aggregate live conntrack by src IP / dst port.
  mkdir -p "$SNAP_DIR" 2>/dev/null || return 0
  {
    echo "=== $(date '+%F %T') spike: $1 rss_kb=${RSS:-0} memavail_kb=$MEMAVAIL conntrack=${CONNTRACK:-na}"
    if [ -r "$NF_CONNTRACK" ]; then
      echo "-- top src --"
      awk '{for(i=1;i<=NF;i++) if($i ~ /^src=/){sub(/^src=/,"",$i); c[$i]++; break}} END{for(k in c) print c[k], k}' "$NF_CONNTRACK" 2>/dev/null | sort -rn | head -n 10
      echo "-- top dport --"
      awk '{for(i=1;i<=NF;i++) if($i ~ /^dport=/){sub(/^dport=/,"",$i); c[$i]++; break}} END{for(k in c) print c[k], k}' "$NF_CONNTRACK" 2>/dev/null | sort -rn | head -n 10
      echo "-- top src+dport --"
      awk '{s=""; d=""; for(i=1;i<=NF;i++){if(s=="" && $i ~ /^src=/) s=substr($i,5); if(d=="" && $i ~ /^dport=/) d=substr($i,7)} if(s!="") c[s":"d]++} END{for(k in c) print c[k], k}' "$NF_CONNTRACK" 2>/dev/null | sort -rn | head -n 10
    else
      echo "nf_conntrack not readable: $NF_CONNTRACK"
    fi
  } >> "$SNAP_LOG" 2>/dev/null
  if [ -f "$SNAP_LOG" ] && [ "$(wc -l < "$SNAP_LOG" 2>/dev/null)" -gt 1000 ]; then
    tail -n 500 "$SNAP_LOG" > "$SNAP_LOG.tmp" 2>/dev/null && mv "$SNAP_LOG.tmp" "$SNAP_LOG"
  fi
  log "spike snapshot taken ($1) -> $SNAP_LOG"
}

report() {
  echo "=== n60pro guard weekly report $(date '+%F %T') ==="
  if [ -f "$HIST" ]; then
    awk '{n++; rss=$4; sub(/rss_kb=/,"",rss); ma=$5; sub(/memavail_kb=/,"",ma); ct=$6; sub(/conntrack=/,"",ct); pid=$3; sub(/pid=/,"",pid);
      if(rss+0>maxrss)maxrss=rss+0; if(rss+0>=196608)over++; if(pid=="none")none++; pids[pid]=1;
      if(minma==""||ma+0<minma)minma=ma+0; if(ct+0>maxct)maxct=ct+0}
      END{d=0; for(k in pids)d++; printf "samples=%d max_rss_kb=%d over192=%d pid_none=%d distinct_pid=%d min_memavail_kb=%d max_conntrack=%d\n", n, maxrss, over, none, d, minma, maxct}' "$HIST"
    echo "window: $(head -n 1 "$HIST" | cut -d' ' -f1-2) .. $(tail -n 1 "$HIST" | cut -d' ' -f1-2)"
  else
    echo "no sample history: $HIST"
  fi
  if [ -f "$LOG" ]; then
    echo "guard actions (log tail):"
    grep -cE 'restarting OpenClash|stopping OpenClash|self-heal' "$LOG" 2>/dev/null | sed 's/^/action_lines=/'
    tail -n 5 "$LOG"
  fi
  if [ -f "$SNAP_LOG" ]; then
    echo "spike snapshots: $(grep -c '^=== ' "$SNAP_LOG" 2>/dev/null)"
    grep '^=== ' "$SNAP_LOG" | tail -n 5
  else
    echo "spike snapshots: 0"
  fi
  for f in /tmp/openclash.log /overlay/openclash-logs/openclash-$(date +%Y%m%d).log; do
    [ -f "$f" ] && echo "openclash log $f bytes=$(wc -c < "$f")"
  done
}

if [ "${1:-}" = "report" ]; then
  MEMAVAIL=0; RSS=0; CONNTRACK=na
  report
  exit 0
fi

NOW=$(date +%s)
# anti-overlap lock: a restart may outlast the 2min cron interval
LOCKDIR="${N60PRO_GUARD_LOCK:-/tmp/n60pro-clash-guard.lock}"
if ! mkdir "$LOCKDIR" 2>/dev/null; then
  LOCK_AGE=$((NOW - $(cat "$LOCKDIR/ts" 2>/dev/null || echo 0)))
  [ "$LOCK_AGE" -lt 300 ] && exit 0
  rm -rf "$LOCKDIR"; mkdir "$LOCKDIR" 2>/dev/null || exit 0
fi
echo "$NOW" > "$LOCKDIR/ts"
trap 'rm -rf "$LOCKDIR"' EXIT INT TERM
if [ -n "${N60PRO_GUARD_MEMAVAIL_KB:-}" ]; then
  MEMAVAIL="$N60PRO_GUARD_MEMAVAIL_KB"
else
  MEMAVAIL=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null)
fi
case "$MEMAVAIL" in ''|*[!0-9]*) MEMAVAIL=999999 ;; esac

PID=""
RSS=""
if [ -n "${N60PRO_GUARD_RSS_KB:-}" ]; then
  RSS="$N60PRO_GUARD_RSS_KB"; PID="sim"
elif [ "${N60PRO_GUARD_NO_PID:-}" = "1" ]; then
  PID=""
else
  PID=$(pidof clash 2>/dev/null | awk '{print $1}')
  [ -n "$PID" ] && RSS=$(awk '/^VmRSS:/{print $2}' "/proc/$PID/status" 2>/dev/null)
fi

CONNTRACK=$(cat "$CONN_COUNT_FILE" 2>/dev/null)
echo "$(date '+%F %T') pid=${PID:-none} rss_kb=${RSS:-0} memavail_kb=$MEMAVAIL conntrack=${CONNTRACK:-na}" >> "$HIST" 2>/dev/null
if [ -f "$HIST" ] && [ "$(wc -l < "$HIST" 2>/dev/null)" -gt 1500 ]; then
  tail -n 720 "$HIST" > "$HIST.tmp" 2>/dev/null && mv "$HIST.tmp" "$HIST"
fi

# spike snapshot: RSS high or conntrack surge vs previous sample.
# Cooldown 600s via PREV_FILE fields: prev_conntrack last_snap_ts
PREV_CONN=""; LAST_SNAP=0
if [ -f "$PREV_FILE" ]; then
  read -r PREV_CONN LAST_SNAP < "$PREV_FILE" 2>/dev/null
fi
case "$LAST_SNAP" in ''|*[!0-9]*) LAST_SNAP=0 ;; esac
SNAP_REASON=""
case "$RSS" in ''|*[!0-9]*) ;; *) [ "$RSS" -ge "$SNAP_RSS_KB" ] && SNAP_REASON="rss ${RSS}kB >= ${SNAP_RSS_KB}kB" ;; esac
case "$CONNTRACK" in ''|*[!0-9]*) ;; *)
  case "$PREV_CONN" in ''|*[!0-9]*) ;; *)
    DELTA=$((CONNTRACK - PREV_CONN))
    if [ "$DELTA" -ge "$SNAP_CONN_DELTA" ]; then
      SNAP_REASON="${SNAP_REASON:+$SNAP_REASON; }conntrack +$DELTA in 2min ($PREV_CONN->$CONNTRACK)"
    fi ;;
  esac ;;
esac
if [ -n "$SNAP_REASON" ] && [ $((NOW - LAST_SNAP)) -ge 600 ]; then
  snapshot "$SNAP_REASON"
  LAST_SNAP=$NOW
fi
echo "${CONNTRACK:-0} $LAST_SNAP" > "$PREV_FILE" 2>/dev/null

# prune restart timestamps older than 1h, count remaining
RECENT=""
COUNT=0
if [ -f "$STATE" ]; then
  for ts in $(cat "$STATE" 2>/dev/null); do
    case "$ts" in ''|*[!0-9]*) continue ;; esac
    if [ $((NOW - ts)) -lt 3600 ]; then
      RECENT="$RECENT $ts"; COUNT=$((COUNT + 1))
    fi
  done
fi
save_state() { echo "$RECENT" > "$STATE" 2>/dev/null; }

act_restart() {
  # $1 = reason, $2 = cmd
  if [ "$MEMAVAIL" -lt "$MEM_CRITICAL_KB" ]; then
    log "MEM CRITICAL memavail=${MEMAVAIL}kB < ${MEM_CRITICAL_KB}kB ($1), stopping OpenClash"
    save_state; $STOP_CMD; exit 0
  fi
  if [ "$COUNT" -ge "$MAX_RESTARTS" ]; then
    log "restart quota exhausted ($COUNT/h) ($1), stopping OpenClash until quota window passes"
    save_state; $STOP_CMD; exit 0
  fi
  RECENT="$RECENT $NOW"; save_state
  log "$1, restarting OpenClash (restart $((COUNT + 1))/$MAX_RESTARTS this hour)"
  $2
  exit 0
}

if [ -z "$PID" ]; then
  if [ -n "${N60PRO_GUARD_ENABLE:-}" ]; then
    ENABLE="$N60PRO_GUARD_ENABLE"
  else
    ENABLE=$(uci -q get openclash.config.enable 2>/dev/null)
  fi
  [ "$ENABLE" = "1" ] || exit 0
  act_restart "clash absent but enable=1, self-heal start" "$START_CMD"
fi

case "$RSS" in ''|*[!0-9]*) exit 0 ;; esac
[ "$RSS" -lt "$THRESH_KB" ] && { save_state; exit 0; }
act_restart "clash RSS ${RSS}kB >= ${THRESH_KB}kB" "$RESTART_CMD"
