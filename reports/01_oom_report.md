# [Bug] OOM — 메모리 보호 정책에 의한 강제 종료

## 1. Description (현상 설명)
- 어플리케이션 `agent-leak-app` 실행 후 약 10분이 경과하면 터미널에 `>>> [SYSTEM] SELF-TERMINATED (Memory Limit Exceeded) <<<` 메시지와 함께 프로세스가 예고 없이 종료됨.
- 발생 조건: `MEMORY_LIMIT=256` 환경변수로 실행. 일정한 패턴으로 메모리가 선형 상승.

## 2. Evidence & Logs (증거 자료)

### monitor.sh 관제 데이터
```
[2026-05-07 14:00:00] PROCESS:agent-leak-app PID:48291 CPU:1.2% MEM:5.1% RSS:34000KB DISK:23%
[2026-05-07 14:03:00] PROCESS:agent-leak-app PID:48291 CPU:1.5% MEM:35.4% RSS:155000KB DISK:23%
[2026-05-07 14:06:00] PROCESS:agent-leak-app PID:48291 CPU:1.4% MEM:68.2% RSS:208000KB DISK:23%
[2026-05-07 14:09:00] PROCESS:agent-leak-app PID:48291 CPU:1.3% MEM:89.5% RSS:248000KB DISK:23%
[2026-05-07 14:10:00] PROCESS:agent-leak-app NOT_RUNNING
```

### 프로그램 실행 로그
```
[CRITICAL] [MemoryGuard] Memory limit exceeded (256MB >= 256MB) / (Recommend Over 256MB)
[CRITICAL] [MemoryGuard] Self-terminating process 48291 to prevent system instability.
>>> [SYSTEM] SELF-TERMINATED (Memory Limit Exceeded) <<<
```

### 그래프 패턴
- MEM%가 5% → 35% → 68% → 89% → 96% 의 **선형 상승**.
- CPU는 1.2~1.5% 범위로 안정적 → CPU 문제 아님.
- RSS가 시간에 비례해 증가 → 힙 메모리 누수 시그널.

## 3. Root Cause Analysis (원인 분석)

### 메모리 누수
어플리케이션 로직 내부에서 생성한 객체가 GC 대상이 되지 못하고 힙에 누적. 전형적 패턴:
- 모듈 레벨 컬렉션에 객체 push만 하고 pop 안 함
- 콜백/이벤트 리스너 해제 누락
- 캐시에 만료 정책 없음

### 시스템 동작 — MemoryGuard
`MEMORY_LIMIT` 환경변수로 지정한 임계치 도달 시 어플리케이션 내장 MemoryGuard가 자체적으로 SIGKILL 발사. OS의 oom-killer가 아닌 **앱 자체 보호 메커니즘**.

이 정책의 의의:
- 시스템 전체 stability 보호 (다른 프로세스가 같이 죽는 것 방지)
- 디버깅 가능한 종료 사유 명시 (oom-killer는 dmesg만 남김)

## 4. Workaround & Verification (조치 및 검증)

### 임시 조치 — MEMORY_LIMIT 상향
```bash
export MEMORY_LIMIT=512   # 256 → 512로 상향
./agent-leak-app
```

### Before / After
| 시점 | MEMORY_LIMIT | 종료까지 시간 |
|---|---|---|
| Before | 256 | ~10분 |
| After | 512 | >30분 (테스트 종료시까지 생존) |

### 근본적 해결 (별도 PR 권장)
- 코드 리뷰 후 누수 위치 식별 (모듈 레벨 list/dict, 캐시, 리스너)
- 주기적 cleanup 함수 호출 또는 weakref 적용
- LRU 캐시로 교체 (mini_redis 패턴 참조)

## 5. 재발 방지

- 배포 전 메모리 프로파일링 자동화 (memray, tracemalloc 등)
- monitor.sh를 cron으로 매분 실행 → 임계치 초과 알림
- MEMORY_LIMIT 외 알람 임계치(80%) 별도 설정
