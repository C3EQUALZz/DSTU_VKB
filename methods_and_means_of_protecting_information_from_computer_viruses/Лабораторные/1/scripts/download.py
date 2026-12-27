"""Fetch the pinned Kaspersky distributions without installing them."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import file_digest
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
folder = root / 'packages'
folder.mkdir(exist_ok=True)


def valid(path, expected):
    if not path.exists():
        return False
    with path.open('rb') as f:
        return file_digest(f, 'sha256').hexdigest() == expected


def download(line):
    checksum, url = line.split()
    assert url.startswith('https://products.s.kaspersky-labs.com/')
    dest = folder / url.split('/')[-1]
    if valid(dest, checksum):
        print('OK', dest.name, flush=True)
        return True
    if '--check' in sys.argv:
        print('Missing or changed:', dest.name, flush=True)
        return False
    part = dest.with_suffix(dest.suffix + '.part')
    result = subprocess.run(['curl', '-4fsSL', '--proto', '=https', '--connect-timeout',
                             '15', '--max-time', '480', '--retry', '2', '--retry-all-errors',
                             '-o', part, url])
    if result.returncode or not valid(part, checksum):
        print('Download or checksum failed:', dest.name, flush=True)
        return False
    part.replace(dest)
    print('SHA256 OK', dest.name, flush=True)
    return True


with ThreadPoolExecutor(max_workers=4) as pool:
    results = list(pool.map(download, (root / 'packages.lock').read_text().splitlines()))
sys.exit(0 if all(results) else 1)
