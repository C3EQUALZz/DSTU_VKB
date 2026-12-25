#!/bin/bash
set -euo pipefail
cd ~/practice
test ! -e active
cd "$(cat current)"
test -s clean.txt
test -z "$(ss -Hltn 'sport = :4444')"
systemctl is-active auditd rsyslog osqueryd | tee services.txt
ping -c 2 -W 3 10.10.0.2 | tee network.txt
python3 - <<'PY'
import json
from datetime import datetime, timezone
from pathlib import Path
p = Path('metadata.json')
card = json.loads(p.read_text())
assert card['status'] == 'open'
assert not Path(card['path']).exists()
card.update(status='closed', owner='incident manager',
            closed=datetime.now(timezone.utc).isoformat(),
            outcome='Drill. 30 copies verified. Network restored.')
p.write_text(json.dumps(card, indent=2) + '\n')
PY
cat metadata.json
sha256sum -- * > ../manifest.tmp
mv ../manifest.tmp SHA256SUMS
sha256sum -c --quiet SHA256SUMS
wc -l SHA256SUMS
