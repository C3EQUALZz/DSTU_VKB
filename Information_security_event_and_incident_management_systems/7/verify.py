"""Compare the original messages with the UDP and Beats copies."""
from pathlib import Path
import json
import sys

folder = Path(sys.argv[1])
tag = sys.argv[2]
remote = (folder / 'remote.log').read_text().splitlines()
events = [json.loads(row) for row in (folder / 'beats.jsonl').open()]
for stage in ('before', 'gap', 'after'):
    name = 'auth.log' if stage == 'gap' else 'syslog'
    marker = tag + '-' + stage
    local = [s for s in (folder / name).read_text().splitlines()
             if s.endswith(marker)]
    udp = [s for s in remote if s.endswith(marker)
           and ' 192.168.56.11 ws1 audit7:' in s]
    beats = [e for e in events if e['message'] in local
             and e['host']['name'] == 'ws1'
             and e['log']['file']['path'] == '/var/log/' + name]
    print(f'{stage:7} {name:9} local={len(local)} '
          f'udp={len(udp)} beats={len(beats)}')
    if len(local) != 1 or len(udp) != int(stage != 'gap') or len(beats) != 1:
        sys.exit('Unexpected delivery counts')
print('PASS: Logstash received all three original lines')
