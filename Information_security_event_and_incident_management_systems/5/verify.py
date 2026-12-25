"""Проверка материалов одного запуска без обращения к Docker."""
import hashlib
import pathlib
import socket
import struct
import sys
from collections import Counter

folder = pathlib.Path(sys.argv[1])
run = folder.name

def check(ok, reason):
    if not ok:
        raise SystemExit('FAIL ' + reason)

def load(name):
    return (folder / name).read_text()

hashes = load('SHA256SUMS').splitlines()
check(len(hashes) == 10, 'manifest')
for line in hashes:
    digest, name = line.split()
    check(hashlib.sha256((folder / name).read_bytes()).hexdigest() == digest, name)
print('PASS SHA-256:', len(hashes))

# tcpdump -i any on Astra Linux SE 1.8.7, classic pcap, Linux cooked v2.
raw = (folder / 'events.pcap').read_bytes()
check(raw[:4] == bytes.fromhex('d4c3b2a1') and
      struct.unpack_from('<I', raw, 20)[0] == 276, 'pcap / SLL2')
offset = 24
messages = []
while offset < len(raw):
    _, _, length, size = struct.unpack_from('<IIII', raw, offset)
    offset += 16
    pkt = raw[offset:offset+length]
    offset += length
    check(len(pkt) == size and pkt[:2] == b'\x08\x00', 'IPv4')
    ip = pkt[20:]
    src = socket.inet_ntoa(ip[12:16])
    dst = socket.inet_ntoa(ip[16:20])
    udp = ip[(ip[0] & 15)*4:]
    sport, port, length, _ = struct.unpack_from('!HHHH', udp)
    target = '127.0.0.1' if src == '127.0.0.1' else '192.168.10.10'
    check(ip[9] == 17 and port == 514 and dst == target and
          len(udp) == length, 'UDP destination')
    messages.append(src + ' ' + udp[8:].decode().rstrip())
    print(src, sport, '->', dst, port, len(udp)-8, 'bytes')

follow = load('follow.txt').splitlines()
check(len(messages) == 4 and Counter(messages) ==
      Counter(s.split(' ', 1)[1] for s in follow), 'packet contents')
central = load('siem.log')
for line in follow:
    check(line in central, 'siem.log')
for n in (1, 2):
    host = 'agent-' + str(n)
    msg = 'SIEM TEST MESSAGE from ' + host
    check(msg in load(host+'.log') and any(
        x.startswith('192.168.10.1'+str(n)+' ') and x.endswith(msg)
        for x in messages), host)
check(any(x.startswith('127.0.0.1 ') and x.endswith('local event OK')
          for x in messages), 'loopback')
check(any(' 192.168.10.12 ' in x and 'INCIDENT-1' in x and
          run in x and x in load('incident_report.txt') for x in follow)
      and 'run='+run in load('agent-2.log'), 'incident')
print('PASS four payloads / tail / SIEM / incident')
local = load('agent-1.log')
for tag, count in [('OFFLINE ', 0), ('ONLINE ', 1)]:
    check(local.count(tag+run) == 1 and central.count(tag+run) == count, tag)
proof = load('test.txt')
check('PASS '+run in proof and proof.count('siem read only, nobody denied') == 2
      and proof.count('2 received, 0% packet loss') == 2, 'test.txt')
print('PASS outage / recovery / permissions / ping')
