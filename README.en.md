# Linux Process Troubleshooting

Analysis reports for three incident types — OOM / CPU Spike / Deadlock — plus monitoring automation.

## Deliverables

```
linux_trouble/
├── scripts/
│   ├── monitor.sh             # Tracks a PID at 5-second intervals (CPU/MEM/RSS/DISK)
│   └── diagnose.sh            # Rapid diagnosis of a live PID (threads/wchan)
└── reports/
    ├── 01_oom_report.md       # Memory leak → MemoryGuard SIGKILL
    ├── 02_cpu_report.md       # CPU runaway → Watchdog SIGTERM
    └── 03_deadlock_report.md  # Multi-thread deadlock → unresponsive
```

## Usage

```bash
# 1) Set environment variables (conditions for the app's boot sequence to pass)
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

# 2) Run the app + start monitoring in a separate terminal
./agent-leak-app &
bash scripts/monitor.sh agent-leak-app 5 120 ./monitor.log

# 3) When termination occurs, fill in the templates under reports/ with excerpts from monitor.log + system logs

# 4) When the process is alive but unresponsive (suspected deadlock)
bash scripts/diagnose.sh agent-leak-app
```

## Diagnostic Flow (Distinguishing the 3 Types)

| Symptom | OOM | CPU | Deadlock |
|---|---|---|---|
| Process terminates | ✅ | ✅ | ❌ (still alive) |
| MEM% rises | ✅ linear increase | ❌ stable | ❌ stable |
| CPU% rises | ❌ stable | ✅ sharp spike | ❌ 0% |
| Last log message | "Memory limit exceeded" | "WATCHDOG SIGTERM" | "WAITING on lock..." |
| Remediation env var | Raise `MEMORY_LIMIT` | Raise `CPU_MAX_OCCUPY` | `MULTI_THREAD_ENABLE=false` |

## Report Writing Principles

Each report follows the same structure:
1. Description (the symptom)
2. Evidence & Logs (objective evidence)
3. Root Cause Analysis (technical cause + OS principles)
4. Workaround & Verification (Before/After)
5. Prevention of Recurrence (systemic improvement)
