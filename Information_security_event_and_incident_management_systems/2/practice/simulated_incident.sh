#!/bin/bash
# Isolated classroom exercise. Creates ten text files and a bounded sleep.
set -eu
cd /tmp/sim_inc
logger -t simulated_incident "START simulated_incident.sh pid=$$"
for i in {1..10}; do
    echo "payload-$i" > "file_$i.txt"
    sleep 1
done
curl -fsS --max-time 5 http://127.0.0.1:8000/ >/dev/null
echo SIM_DONE > done.txt
echo "$$" > fakepid.pid
logger -t simulated_incident "SIM_DONE pid=$$ files=10"
exec sleep 1800
