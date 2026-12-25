"""Show the records matching the lab examples, without dumping unrelated events."""
import json
from pathlib import Path
import sys

folder = Path(sys.argv[1] if len(sys.argv) > 1 else 'evidence/latest')
events = [json.loads(row) for row in (folder / 'beats.jsonl').open()]
for needle in ('Test message from Astra Linux to MaxPatrol', 'тестовое событие',
               'pam_unix(su-l:auth): authentication failure'):
    matches = [e for e in events if needle in e['message']
               and e['host']['name'] == 'ws1']
    if not matches:
        sys.exit('Missing: ' + needle)
    e = matches[-1]
    path = e['log']['file']['path']
    print(e['host']['name'], path, e['@timestamp'])
    print(e['message'])
    if 'lab' in e:
        print('Logstash rule:', e['lab'])
    local = (folder / Path(path).name).read_text().splitlines()
    if e['message'] not in local:
        sys.exit('No exact match in ' + path)
