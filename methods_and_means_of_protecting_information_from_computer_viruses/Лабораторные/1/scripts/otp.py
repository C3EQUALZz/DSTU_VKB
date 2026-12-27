"""Generate the current TOTP for the local labadmin account, RFC 6238."""
import base64
import hashlib
import hmac
from pathlib import Path
import time

secret = (Path(__file__).resolve().parents[1] / '.local/otp').read_text().strip()
counter = int(time.time() // 30).to_bytes(8, 'big')
digest = hmac.new(base64.b32decode(secret), counter, hashlib.sha1).digest()
offset = digest[-1] & 15
code = int.from_bytes(digest[offset:offset+4], 'big') & 0x7fffffff
print(f'{code % 1000000:06d}')
