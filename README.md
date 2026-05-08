# Linux 프로세스 트러블슈팅

OOM / CPU Spike / Deadlock 3종 분석 보고서 + 관제 자동화.

## 산출물

```
linux_trouble/
├── scripts/
│   ├── monitor.sh             # 5초 간격 PID 추적 (CPU/MEM/RSS/DISK)
│   └── diagnose.sh            # 살아있는 PID 신속 진단 (스레드/wchan)
└── reports/
    ├── 01_oom_report.md       # 메모리 누수 → MemoryGuard SIGKILL
    ├── 02_cpu_report.md       # CPU 폭주 → Watchdog SIGTERM
    └── 03_deadlock_report.md  # 멀티스레드 교착 → 무응답
```

## 사용

```bash
# 1) 환경변수 설정 (앱 부트 시퀀스 통과 조건)
export AGENT_HOME=$HOME/agent-app
export AGENT_PORT=15034
export AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
export AGENT_KEY_PATH=$AGENT_HOME/api_keys
export AGENT_LOG_DIR=$AGENT_HOME/logs
export MEMORY_LIMIT=256
export CPU_MAX_OCCUPY=90
export MULTI_THREAD_ENABLE=true

mkdir -p $AGENT_UPLOAD_DIR $AGENT_KEY_PATH $AGENT_LOG_DIR
echo agent_api_key_test > $AGENT_KEY_PATH/secret.key

# 2) 앱 실행 + 별도 터미널에서 관제 시작
./agent-leak-app &
bash scripts/monitor.sh agent-leak-app 5 120 ./monitor.log

# 3) 종료 발생 시 reports/ 의 템플릿에 monitor.log 발췌 + 시스템 로그 채워 넣기

# 4) 살아있는데 무응답일 때 (deadlock 의심)
bash scripts/diagnose.sh agent-leak-app
```

## 진단 흐름 (3종 구별법)

| 증상 | OOM | CPU | Deadlock |
|---|---|---|---|
| 프로세스 종료 | ✅ | ✅ | ❌ (살아있음) |
| MEM% 상승 | ✅ 선형 증가 | ❌ 안정 | ❌ 안정 |
| CPU% 상승 | ❌ 안정 | ✅ 급증 | ❌ 0% |
| 로그 마지막 메시지 | "Memory limit exceeded" | "WATCHDOG SIGTERM" | "WAITING on lock..." |
| 조치 환경변수 | `MEMORY_LIMIT` 상향 | `CPU_MAX_OCCUPY` 상향 | `MULTI_THREAD_ENABLE=false` |

## 보고서 작성 원칙

각 보고서는 동일 구조:
1. Description (현상)
2. Evidence & Logs (객관적 증거)
3. Root Cause Analysis (기술적 원인 + OS 원리)
4. Workaround & Verification (Before/After)
5. 재발 방지 (시스템적 개선)
