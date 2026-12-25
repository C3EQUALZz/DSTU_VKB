#!/bin/bash
echo "[$(date)] MaxPatrol SIEM LAB started" >> /opt/maxpatrol/logs/siem.log
while true; do
    nc -lu 514 >> /opt/maxpatrol/logs/siem.log
done
