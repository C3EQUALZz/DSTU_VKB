from datetime import datetime
import sys
import shutil
from collections import Counter
from events import packets, failures, recent

mode = sys.argv[1]
now = datetime.utcnow()
rows = list(packets(now=now))
width = shutil.get_terminal_size().columns
print(now.strftime('%H:%M:%S UTC'), mode)
if mode == '1h':
    failed = failures(recent(rows, 3600, now))
    counts = Counter((e['source_ip'], e['event_type'], e['sample'])
                     for e in failed)
    print('Count    Address         Type    Origin')
    for (ip, kind, test), n in counts.most_common():
        print(f'{n:5}    {ip:15} {kind:7}', 'TEST' if test else 'OS')
elif mode == 'maxpatrol-agent':
    beats = [r for r in rows if r[2].startswith('lab8-agent')]
    print('ws1 / educational service')
    if beats:
        t, host, msg = beats[-1]
        age = int((now - t).total_seconds())
        print(msg, f'Age: {age}s', sep='\n')
        print('ONLINE' if -5 <= age <= 20 else 'STALE')
    else:
        print('NO DATA')
else:
    if mode == 'sshd':
        tail = [r for r in rows if r[2].startswith('sshd')][-10:]
    else:
        tail = recent(rows, 86400, now)[-50:]
    for t, host, msg in tail:
        print(f'{t:%H:%M:%S} {msg}'[:width-1])
