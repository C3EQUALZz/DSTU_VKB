#!/bin/bash
# Optional exercise. Plain text markers and local GET only, no received commands.
set -eu
cd /tmp/.sim_fake
MARKER=FAKE_VIRUS_TEST_2025
echo "$MARKER" > MARKER.txt
echo "$(date -Iseconds) simulator started" > activity.log
logger -t simulator_fake "START harmless_simulator.sh marker=$MARKER pid=$$"
for i in {1..8}; do
    printf "%s\npayload-id:%02d\nrand:%s\n" "$MARKER" "$i" "$(head -c 12 /dev/urandom | base64)" > "payload_$i.txt"
    sleep 0.5
done
cat > .hidden_payload.py <<'PY'
#!/usr/bin/env python3
for i in range(3):
    print("FAKE_VIRUS_TEST_2025")
PY
chmod +x .hidden_payload.py
echo "$$" > fake_worker.pid
echo "$(date -Iseconds) SIM_DONE" > done.txt
logger -t simulator_fake "SIM_DONE pid=$$ files=8"
for i in {1..360}; do
    echo "$(date -Iseconds) heartbeat" >> heartbeat.log
    curl -fsS --max-time 2 http://127.0.0.1:8000/heartbeat >/dev/null || true
    sleep 5
done
