#!/bin/bash
set -euo pipefail
umask 077
mkdir -p ~/incidents
cd ~/incidents
id=$(date -u +%Y%m%dT%H%M%SZ)
mkdir "$id"
cd "$id"
python3 - "$id" "$1" "$2" "$3" <<'PY'
import getpass, json, socket, sys
from datetime import datetime, timezone
ident, summary, severity, path = sys.argv[1:]
card = dict(id=ident, time=datetime.now(timezone.utc).isoformat(),
            reporter=getpass.getuser(), host=socket.gethostname(),
            summary=summary, severity=severity, status="open",
            owner="analyst", path=path)
with open("metadata.json", "x") as f:
    json.dump(card, f, indent=2)
PY
cp metadata.json open.json
echo "$PWD"
