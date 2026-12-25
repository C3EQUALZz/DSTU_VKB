#!/bin/bash
while true; do
  echo "$(date) | HOST: $(hostname) | EVENT: TEST_EVENT" >> /opt/maxpatrol/logs/events.log
  sleep 5
done
