#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
docker compose --profile beats up -d --no-deps logstash
./lab server 'sudo tee /etc/ssh/sshd_config.d/70-beats.conf >/dev/null &&
  sudo sshd -t && sudo systemctl reload ssh' < practice/forward.conf
sleep 3
if ! ./lab server "ss -lntH | grep -q '192.168.56.10:5044 '"; then
  docker compose exec -T server ssh -fNT -i /disk/client -p 2222 \
    -o BatchMode=yes -o ExitOnForwardFailure=yes \
    -o UserKnownHostsFile=/disk/known_hosts \
    -o StrictHostKeyChecking=yes \
    -R 192.168.56.10:5044:logstash:5044 lab@127.0.0.1
fi
./lab server "sudo ss -lntp | grep ':5044 '"
for i in {1..60}; do
  if docker compose exec -T logstash bash -c ': > /dev/tcp/127.0.0.1/5044' 2>/dev/null; then
    docker compose logs --tail 4 logstash
    exit 0
  fi
  sleep 2
done
docker compose logs --tail 20 logstash
exit 1
