"""Read the RFC 3164 packets stored by rsyslog. Times are UTC."""
import re
from collections import defaultdict, deque
from datetime import datetime, timedelta
from ipaddress import ip_address
from pathlib import Path

LOG = Path('/opt/maxpatrol/logs/siem.log')
HEADER = re.compile(r'^<\d+>(\w+ +\d+ \d+:\d+:\d+) (\S+) (.+)')
FAIL = re.compile(r'failed password|invalid user|authentication failure'
                  r'|failed publickey', re.I)
ADDRESS = re.compile(r'(?:\bfrom\s+|\brhost=)([\da-f:.]+)', re.I)


def packets(path=LOG, now=None):
    now = now or datetime.utcnow()
    with path.open(errors='replace') as stream:
        for line in stream:
            match = HEADER.match(line)
            if not match:
                continue
            stamp, host, msg = match.groups()
            try:
                dt = datetime.strptime(f'{now.year} {stamp}',
                                       '%Y %b %d %H:%M:%S')
                if dt > now + timedelta(minutes=5):
                    dt = dt.replace(year=now.year - 1)
            except ValueError:
                continue
            yield dt, host, msg


def failures(rows):
    for dt, host, msg in rows:
        tag = msg.split(':', 1)[0].split('[')[0]
        if re.search(r'connection closed|disconnected from', msg, re.I):
            continue
        if tag not in ('sshd', 'sshd-session', 'su', 'login',
                       'lab8-sshd', 'lab8-pam') or not FAIL.search(msg):
            continue
        found = ADDRESS.search(msg)
        try:
            ip = str(ip_address(found[1])) if found else ''
        except ValueError:
            ip = ''
        kind = 'ssh' if 'sshd' in tag else 'auth'
        yield dict(datetime=dt, date=dt.date(), time=dt.time(),
                   source_ip=ip, event_type=kind, host=host,
                   sample=tag.startswith('lab8-'), message=msg)


def alarms(events):
    queues = defaultdict(deque)
    for row in sorted(events, key=lambda x: x['datetime']):
        ip, t = row['source_ip'], row['datetime']
        if not ip:
            continue
        q = queues[ip, row['sample'], row['host']]
        while q and (t - q[0]).total_seconds() > 60:
            q.popleft()
        q.append(t)
        if len(q) == 5:
            yield dict(source_ip=ip, start=q[0], end=t,
                       count=len(q), sample=row['sample'])


def recent(rows, seconds, now):
    return [r for r in rows if 0 <= (now - r[0]).total_seconds() <= seconds]
