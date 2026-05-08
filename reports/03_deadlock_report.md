# [Bug] Deadlock — 멀티스레드 무응답 상태

## 1. Description
- `agent-leak-app` 실행 후 프로세스는 살아 있으나(`PID` 존재) CPU/메모리 변화가 없고 로그 출력이 멈춤.
- 외부 요청에 응답 없음. SIGINT(Ctrl+C)로만 종료됨.

## 2. Evidence & Logs

### PID 존재 + CPU 정체
```
$ ps -ef | grep agent-leak-app
ubuntu  53442  1234  0 16:00 pts/0  00:00:01  /opt/agent-leak-app

$ top -p 53442 -b -n 3 -d 5
%CPU: 0.0   0.0   0.0   ← 변화 없음
RES : 22M   22M   22M   ← 변화 없음
```

### 스레드 상태 (`top -H` 또는 `ps -L`)
```
$ ps -L -p 53442 -o tid,wchan,stat
   TID WCHAN          STAT
 53442 futex_wait     S
 53443 futex_wait     S        ← 스레드 A: 락 대기
 53444 futex_wait     S        ← 스레드 B: 락 대기
 53445 futex_wait     S
```

모든 스레드가 `futex_wait` 상태 → **mutex/lock에서 대기 중**.

### 마지막 어플리케이션 로그
```
[INFO]  [Worker-A] Acquired lock_1, waiting for lock_2...
[INFO]  [Worker-B] Acquired lock_2, waiting for lock_1...
[INFO]  [Worker-A] WAITING on lock_2 (60s elapsed)
[WARN]  [Worker-B] WAITING on lock_1 (60s elapsed)
... (이후 로그 없음)
```

## 3. Root Cause Analysis

### 교착상태 (Deadlock)
- Worker-A는 `lock_1` 보유 + `lock_2` 대기
- Worker-B는 `lock_2` 보유 + `lock_1` 대기
- 두 스레드가 서로의 자원을 기다리며 영원히 진행 못 함 → 4대 조건 모두 만족
  1. **Mutual Exclusion**: 락은 동시에 한 스레드만 보유
  2. **Hold and Wait**: 락 보유 상태에서 추가 락 대기
  3. **No Preemption**: OS가 강제로 락을 뺏지 못함
  4. **Circular Wait**: A→B→A 순환

### 식사하는 철학자들 문제 변형

## 4. Workaround & Verification

### 임시 조치 — 멀티스레드 비활성화
```bash
export MULTI_THREAD_ENABLE=false   # true → false
./agent-leak-app
```

### Before / After
| MULTI_THREAD_ENABLE | 결과 |
|---|---|
| true (Before) | 60~90초 후 데드락, 무응답 |
| false (After) | 단일 스레드로 순차 처리, 데드락 회피 |

### 근본 해결 (별도 PR)
- **락 획득 순서 정렬** (예: lock_1 → lock_2 항상 같은 순서)
- **타임아웃 적용** (`lock.acquire(timeout=N)`)
- 가능하면 **lock-free 자료구조** 또는 **메시지 큐** 패턴

## 5. 재발 방지
- 멀티스레드 코드 리뷰 시 락 획득 순서 매트릭스 작성 강제
- `py-spy dump --pid` 로 hung 프로세스의 스택 자동 캡처
- 통합 테스트에 **락 순서 fuzzing** 추가
