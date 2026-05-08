#!/usr/bin/env bash
# 프로세스 1개를 5초 간격으로 N회 관제. CPU/MEM/RSS 추적.
# Usage: monitor.sh <process_name> [interval_sec=5] [count=120] [out=./monitor.log]
set -euo pipefail

PROC="${1:?process name required}"
INTERVAL="${2:-5}"
COUNT="${3:-120}"
OUT="${4:-./monitor.log}"

echo "[INFO] PID 모니터링 시작: process=$PROC interval=${INTERVAL}s count=$COUNT"
echo "[INFO] 출력: $OUT"

for i in $(seq 1 "$COUNT"); do
  TS=$(date '+%Y-%m-%d %H:%M:%S')
  PID=$(pgrep -f "$PROC" | head -1 || true)
  if [ -z "$PID" ]; then
    echo "[$TS] PROCESS:$PROC NOT_RUNNING" | tee -a "$OUT"
  else
    # ps 한 번에 CPU/%MEM/RSS 가져옴
    LINE=$(ps -p "$PID" -o pid=,%cpu=,%mem=,rss= 2>/dev/null | awk '{printf "PID:%s CPU:%s%% MEM:%s%% RSS:%sKB", $1, $2, $3, $4}')
    DISK=$(df / | tail -1 | awk '{print $5}')
    echo "[$TS] PROCESS:$PROC $LINE DISK:$DISK" | tee -a "$OUT"
  fi
  sleep "$INTERVAL"
done
