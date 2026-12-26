#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
curl -fsSL --retry 3 https://pypi.org/pypi/pip/json -o "$tmp/info"
python3 - "$tmp" <<'PY'
import json, sys, subprocess, hashlib
from pathlib import Path
folder = Path(sys.argv[1])
files = json.loads((folder / 'info').read_text())['urls']
wheel = next(f for f in files if f['filename'].endswith('py3-none-any.whl'))
path = folder / wheel['filename']
subprocess.run(['curl', '-fsSL', wheel['url'], '-o', path], check=True)
assert hashlib.sha256(path.read_bytes()).hexdigest() == wheel['digests']['sha256']
PY
(cd "$tmp" && COPYFILE_DISABLE=1 tar --no-xattrs -cf - *.whl) |
  ./lab server 'mkdir -p wheels && tar -C wheels -xf - &&
    ~/venv/bin/python -m pip install --no-index --find-links=wheels -U pip &&
    ~/venv/bin/python -m pip install --no-index pandas matplotlib python-dateutil'
