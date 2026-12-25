#!/bin/bash
set -eu
id
if cat /etc/shadow >/dev/null; then
    echo 'Unexpected access' >&2
    exit 1
else
    echo "lab: exit=$?"
fi
sudo cat /etc/shadow >/dev/null
echo "sudo: exit=$?"
python3 - <<'PY'
import os
for path in ('/etc/passwd', '/etc/shadow', '/etc/group'):
    try:
        fd = os.open(path, os.O_WRONLY)
    except PermissionError as err:
        print(path, err.strerror)
    else:
        os.close(fd)
        raise SystemExit('Unexpected write access')
PY
