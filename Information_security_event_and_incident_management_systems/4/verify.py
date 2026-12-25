"""Cross-check an exported lab 4 case. Run with Python 3."""
import hashlib
import json
import re
import sys
from datetime import datetime
from pathlib import Path

case = Path(sys.argv[1])


def lines(name):
    return (case / name).read_text().splitlines()


def check(ok, label):
    if not ok:
        raise SystemExit('FAIL ' + label)
    print('PASS', label)


manifest = lines('SHA256SUMS')
for item in manifest:
    digest, name = item.split('  ', 1)
    if Path(name).name != name or hashlib.sha256(
            (case / name).read_bytes()).hexdigest() != digest:
        raise SystemExit('Checksum mismatch: ' + name)
check(len(manifest) > 0, f'SHA256 x {len(manifest)}')
check(all('lost 0' in lines(f) and 'enabled 1' in lines(f)
          for f in ('before', 'after')), 'audit enabled, lost=0')

created = {}
calls = {}
for row in lines('audit.raw'):
    serial = row.split()[1]
    if row.startswith('type=PATH ') and 'nametype=CREATE' in row:
        m = re.search(r'name="(file_\d+\.bin)"', row)
        if m:
            created[serial] = m[1]
    if row.startswith('type=SYSCALL ') and 'key="temp_payload"' in row:
        if 'success=yes' in row and 'comm="dd"' in row:
            calls[serial] = re.search(r' pid=(\d+) ', row)[1]
names = {f'file_{i}.bin' for i in range(1, 1001)}
pids = {re.search(r' pid=(\d+) ', r)[1]
        for r in lines('exec_calls.txt') if 'comm="dd"' in r}
check(len(calls) == 1000 and set(calls) == set(created)
      and set(created.values()) == names and set(calls.values()) == pids
      and lines('files.txt')[-1] == '1000 files, 1024000 bytes',
      '1000 dd / CREATE pairs, 1024000 bytes reported')

events = [json.loads(x) for x in lines('eve.json')]
ports = [int(x.split()[-1]) for x in lines('requests.txt')
         if x.startswith('HTTP 200 port')]
http = [x for x in events if x['event_type'] == 'http'
        and x['src_port'] in ports and x['dest_port'] == 8080]
alerts = [x for x in events if x['event_type'] == 'alert'
          and x['alert']['signature_id'] == 1000001
          and x['src_port'] in ports]
check(len(ports) == 4 and [x['src_port'] for x in http] == ports
      and all(x['http']['status'] == 200 for x in http)
      and [x['http']['http_user_agent'] for x in http] ==
      ['EduBrowser/1.0'] + ['BadBot/1.0'] * 3, '4 HTTP responses')
check([x['flow_id'] for x in alerts] ==
      [x['flow_id'] for x in http[1:]], '0 control alerts, 3 BadBot')
for event in alerts:
    port = event['src_port']
    msg, = [r for r in lines('fast.log') if f':{port} ->' in r
            and '[1:1000001:1]' in r]
    copy, = [r for r in lines('notices.log') if r.endswith(msg)]
    dt = datetime.fromisoformat(copy.split()[0])
    diff = dt - datetime.strptime(event['timestamp'],
                                  '%Y-%m-%dT%H:%M:%S.%f%z')
    print(f'port {port}: rsyslog +{diff.total_seconds()*1000:.3f} ms')
cats = [r for r in lines('shadow_read.txt') if 'comm="cat"' in r]
check(len(cats) == 2 and 'success=no exit=-13' in cats[0]
      and ' uid=1000 ' in cats[0] and 'success=yes' in cats[1]
      and ' uid=0 ' in cats[1], 'shadow: denied, then allowed')
for key in ('passwd', 'shadow', 'group'):
    rows = lines(key + '_changes.txt')
    check(len(rows) == 1 and 'success=no exit=-13' in rows[0],
          f'/etc/{key}: write access denied')
