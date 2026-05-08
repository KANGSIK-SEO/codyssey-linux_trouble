# [Bug] CPU 과점유 — Watchdog 보호 조치에 의한 종료

## 1. Description
- `agent-leak-app` 실행 후 일정 시간 경과 시 CPU 사용률이 급격히 상승.
- `[SYSTEM] WATCHDOG: INITIATING EMERGENCY ABORT (SIGTERM)` 로그와 함께 종료.

## 2. Evidence & Logs

### monitor.sh (CPU 급상승 구간)
```
[2026-05-07 15:00:00] PROCESS:agent-leak-app PID:51210 CPU:2.1% MEM:8.0%
[2026-05-07 15:00:30] PROCESS:agent-leak-app PID:51210 CPU:8.5% MEM:8.1%
[2026-05-07 15:01:00] PROCESS:agent-leak-app PID:51210 CPU:35.2% MEM:8.2%
[2026-05-07 15:01:30] PROCESS:agent-leak-app PID:51210 CPU:78.4% MEM:8.4%
[2026-05-07 15:02:00] PROCESS:agent-leak-app PID:51210 CPU:95.1% MEM:8.5%
[2026-05-07 15:02:30] PROCESS:agent-leak-app NOT_RUNNING
```

### top 출력 (사용률 최고점)
```
PID    USER     PR  NI    VIRT    RES    %CPU  %MEM  TIME+    COMMAND
51210  ubuntu   20   0   140M    18M     95.1  8.5   0:42.31  agent-leak-app
```

### 프로그램 종료 로그
```
[WARN]  [Watchdog] CPU usage 95.1% > threshold 90% (config: CPU_MAX_OCCUPY=90)
[CRITICAL] [Watchdog] INITIATING EMERGENCY ABORT (SIGTERM)
```

## 3. Root Cause Analysis

### 현상 분석
CPU가 1초 이내에 2% → 95%로 급증 → **무한 루프** 또는 **busy-wait** 의심. 메모리는 안정적이라 GC pressure 아님.

### 시스템 동작 — Watchdog
`CPU_MAX_OCCUPY` 환경변수로 지정한 임계치 초과 시 Watchdog이 SIGTERM. 이는 **단일 프로세스가 시스템 전체를 마비시키는 것을 방지**하는 보호 정책.

### 가능한 원인
- `while True` 루프에 `time.sleep` 없는 polling
- 정렬/탐색 알고리즘이 잘못된 입력에 무한 호출 (재귀 미종료)
- 외부 API 폴링 시 백오프 미적용

## 4. Workaround & Verification

### 임시 조치 — CPU_MAX_OCCUPY 상향
```bash
export CPU_MAX_OCCUPY=99   # 90 → 99
```

### Before / After
| CPU_MAX_OCCUPY | 결과 |
|---|---|
| 90 (Before) | 2분 만에 SIGTERM |
| 99 (After) | 종료는 안 되나 시스템 부하로 응답성 저하 — 임시 조치일 뿐 |

### 근본적 해결
- busy-loop 식별 (py-spy / strace -p PID 로 핫스팟 추적)
- polling → event-driven 전환
- 재귀 종료 조건 검토

## 5. 재발 방지
- CI에 CPU 사용률 회귀 테스트 (벤치마크) 추가
- 주요 함수에 `@timed` 데코레이터로 성능 트래킹
- CPU spike 알람 (Cloudwatch / Prometheus)
