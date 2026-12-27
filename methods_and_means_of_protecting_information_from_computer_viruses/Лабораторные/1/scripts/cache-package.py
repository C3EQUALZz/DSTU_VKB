"""Build a small KSC package which uses a locally staged vendor DEB."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import hashlib

root = Path(__file__).resolve().parents[1]
folder = root / 'packages'
deb = 'kesl_12.5.0-1569_amd64.deb'
digest = next(line.split()[0] for line in (root / 'packages.lock').read_text().splitlines() if line.endswith('/'+deb))
assert hashlib.sha256((folder / deb).read_bytes()).hexdigest() == digest
wrapper = f'''#!/bin/sh
set -eu
cd "$(dirname "$0")"
deb={deb}
if [ ! -f "$deb" ]; then
    cp "/var/cache/ksc-lab/$deb" "./$deb"
fi
echo "{digest}  $deb" | sha256sum -c -
exec /bin/sh ./akinstall.sh "$@"
'''
with ZipFile(folder / 'KESL-lab.zip') as source, ZipFile(folder / 'KESL-cache.zip', 'w') as package:
    for entry in source.infolist():
        if entry.filename.endswith('.deb'):
            continue
        data = source.read(entry)
        if entry.filename == 'kesl.kud':
            data = data.replace(b'Executable=akinstall.sh', b'Executable=cached-install.sh')
        package.writestr(entry, data)
    entry = ZipInfo('cached-install.sh')
    entry.external_attr = 0o100755 << 16
    package.writestr(entry, wrapper, compress_type=ZIP_DEFLATED)
print(package.filename)
