#!/bin/bash
set -eu
url=http://127.0.0.1:8080/
dir=$(mktemp -d)
printf 'EDU\n' >"$dir/index.html"
python3 -u -m http.server 8080 --bind 127.0.0.1 \
    --directory "$dir" >http.log 2>&1 &
pid=$!
trap 'kill "$pid" || true; wait "$pid" || true' EXIT
sleep 2
kill -0 "$pid"
for agent in EduBrowser/1.0 BadBot/1.0 BadBot/1.0 BadBot/1.0
do
    echo "$(date -u +%T) $agent"
    curl -fsS -A "$agent" -o /dev/null --max-time 4 \
        -w 'HTTP %{http_code} port %{local_port}\n' "$url"
    sleep 5
done
