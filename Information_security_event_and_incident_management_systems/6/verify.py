from pathlib import Path
import sys
import json

root = Path(sys.argv[1])
run = root.name


def read(name):
    return (root / name).read_text().splitlines()


local = read('local.log')
remote = read('received.log')
events = read('events.log')
conf = json.loads((root / 'monitor.json').read_text())
assert conf['agents']['ws1'] == '192.168.56.11'
group = conf['groups']['Astra']
assert 'ws1' in group['members'] and group['enabled']
assert group['timeout'] == 15
positions = []
for state in ('STOPPED', 'RESTORED'):
    token = f'{state} {run}'
    assert sum(token in r for r in local) == 1
    matches = [i for i, r in enumerate(remote)
               if token in r and '192.168.56.11 ws1 lab6 ' in r]
    assert len(matches) == 1
    positions.append(matches[0])
    print(remote[matches[0]])
a, b = positions
assert a < b
pulse = [s.split(' mp6 ', 1)[1].strip()
         for s in remote[a+1:b] if '192.168.56.11 ws1 mp6 ' in s]
assert pulse and all(s in events for s in pulse)
print('PASS: both markers, matching agent records:', len(pulse))
