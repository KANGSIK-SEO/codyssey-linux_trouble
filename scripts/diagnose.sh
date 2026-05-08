#!/usr/bin/env bash
# 데드락/CPU/메모리 신속 진단 — 살아있는 PID에 대해 핵심 정보 출력
set -euo pipefail

PROC="${1:?process name required}"
PID=$(pgrep -f "$PROC" | head -1 || true)
if [ -z "$PID" ]; then
  echo "[INFO] $PROC 실행 중 아님."
  exit 0
fi

echo "=== Process: $PROC (PID=$PID) ==="
echo ""
echo "[ps -p ...]"
ps -p "$PID" -o pid,ppid,user,%cpu,%mem,rss,vsz,stat,start,time,command
echo ""
echo "[Threads — ps -L]"
ps -L -p "$PID" -o pid,tid,%cpu,stat,wchan,command | head -20
echo ""
echo "[wchan: 어디서 wait 중인가]"
ps -L -p "$PID" -o tid,wchan
echo ""
echo "[/proc/$PID/status (요약)]"
grep -E "^(State|Threads|VmRSS|VmSize|voluntary|nonvoluntary)" /proc/$PID/status 2>/dev/null || true
