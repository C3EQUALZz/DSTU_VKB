#!/bin/bash
set -eu
[ "${ACCEPT_KASPERSKY:-}" = yes ] || exit 2
if ! test -e /var/opt/kaspersky/klnagent_srv/iam/initial_token.txt; then
    echo "IAM initial token is absent, check the existing Web Console."
    exit 1
fi
umask 077
cat >/etc/ksc-web-console-setup.json <<'JSON'
{
  "address": "ksc-server",
  "port": 8080,
  "trusted": {
    "KSC Linux 16.3": {
      "iamHost": "ksc-server",
      "iamOAuthPort": 4444,
      "iamProxyPort": 9050,
      "iamCertPath": "/var/opt/kaspersky/klnagent_srv/iam/main_certificate.pem",
      "iamPATPath": "/var/opt/kaspersky/klnagent_srv/iam/initial_token.txt",
      "kscPort": 13299,
      "kscCertPath": "/var/opt/kaspersky/klnagent_srv/1093/cert/klserver.cer"
    }
  },
  "certDomain": "ksc-server",
  "acceptEula": true
}
JSON
umask 022
dpkg -i /home/lab/ksc-web*.deb
