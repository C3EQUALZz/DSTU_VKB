#!/usr/bin/env python3
"""Verify a saved single experiment using only the Python standard library."""
from collections import Counter
import csv
from datetime import datetime, timedelta
from pathlib import Path
import sys
sys.dont_write_bytecode = True
from practice.events import alarms, failures, packets, recent

folder = Path('evidence/latest')


def read(name):
    with (folder / name).open() as f:
        return list(csv.DictReader(f))


local = (folder / 'auth.log').read_text().splitlines()
log = folder / 'siem.log'
raw = log.read_text()
assert 'REJECT_ADMIN' in Path('evidence/filter.txt').read_text(errors='replace')
assert 'REJECT_ADMIN' not in raw
assert len(local) == 9
for line in local:
    assert raw.count(line.split(' ', 1)[1]) == 1, line
print('PASS: 9/9 forwarded, admin packet captured and filtered')

details = read('details.csv')
base = datetime.fromisoformat(details[-1]['datetime'])
rows = list(packets(log, base))
events = list(failures(rows))
assert len(details) == len(events) == 8
for item, row in zip(events, details):
    assert {k: str(v) for k, v in item.items()} == row
assert sum(e['sample'] for e in events) == 7
assert all('Accepted' not in e['message'] for e in events)
expected = {('192.0.2.40', 'ssh'): 5, ('192.0.2.50', 'ssh'): 1,
            ('192.0.2.50', 'auth'): 1, ('192.168.56.12', 'ssh'): 1}
assert Counter((x['source_ip'], x['event_type']) for x in events) == expected
assert {(x['source_ip'], x['event_type']): int(x['count'])
        for x in read('brute_force_events.csv')} == expected
print('PASS: 1 OS failure + 7 test failures, 4 CSV groups')
alerts = list(alarms(events))
assert len(alerts) == 1 and alerts[0]['source_ip'] == '192.0.2.40'
assert read('incidents.csv') == [{k: str(v) for k, v in alerts[0].items()}]
assert (folder / 'brute_force_report.pdf').read_bytes().startswith(b'%PDF')
print('PASS: 1 test alert, PDF present')
for span in (60, 61):
    series = [dict(events[1], datetime=base + timedelta(seconds=n))
              for n in (0, 10, 20, 30, span)]
    assert len(list(alarms(series))) == int(span == 60)
for span in (3600, 86400):
    sample = [(base - timedelta(seconds=n),) for n in (-1, 0, span, span+1)]
    assert recent(sample, span, base) == sample[1:3]
print('PASS: 60/61 seconds, 1 h and 24 h boundaries')
