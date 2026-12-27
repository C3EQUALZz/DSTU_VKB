#!/bin/bash
# Build a self-contained offline installer from the KSC distribution directory.
set -euo pipefail
[ "${ACCEPT_KASPERSKY:-}" = yes ] || exit 2
[ "$(id -u)" = 0 ] || exit 3
source_dir=/var/opt/kaspersky/klnagent_srv/1093/.working/share_srv/Packages/kesl_12.5.0.1569
umask 077
cd "$source_dir"
grep -q '^EULA_AGREED=Yes' autoinstall.ini
grep -q '^PRIVACY_POLICY_AGREED=Yes' autoinstall.ini
grep -q '^USE_KSN=No' autoinstall.ini
echo 'ad1c5cfd7e14a704a3727e6ae04caec747bde09867805d175f7055bc073382ef  kesl_12.5.0-1569_amd64.deb' | sha256sum -c -
install -d -m 0700 /var/cache/ksc-lab/offline
out=/var/cache/ksc-lab/offline/KESL-12.5-lab.sh
cat > "$out" <<'STUB'
#!/bin/bash
set -euo pipefail
[ "${ACCEPT_KASPERSKY:-}" = yes ] || exit 2
[ "$(id -u)" = 0 ] || exit 3
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
base=$(awk '/^__ARCHIVE__$/ {print NR+1; exit}' "$0")
tail -n +"$base" "$0" | tar -xf - -C "$work"
cd "$work"
sh ./cached-install.sh
exit 0
__ARCHIVE__
STUB
tar -cf - . >>"$out"
chmod 0700 "$out"
ls -lh "$out"
"$out"
