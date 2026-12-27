#!/bin/bash
set -eu
[ "${ACCEPT_KASPERSKY:-}" = yes ] || exit 2
if ! dpkg-query -W ksc64 >/dev/null 2>&1; then dpkg -i /home/lab/ksc64*.deb; fi
if systemctl is-active --quiet kladminserver_srv; then exit 0; fi
getent group kladmins >/dev/null || groupadd kladmins
for u in ksuser svcuser iamuser; do
    id "$u" >/dev/null 2>&1 || useradd -m -g kladmins "$u"
done
umask 077
export KLAUTOANSWERS=/run/ksc.answers
trap 'rm -f "$KLAUTOANSWERS"' EXIT
cat > "$KLAUTOANSWERS" <<ANSWERS
EULA_ACCEPTED=1
PP_ACCEPTED=1
KLSRV_UNATT_SERVERADDRESS=ksc-server
KLSRV_UNATT_KLADMINSGROUP=kladmins
KLSRV_UNATT_KLSRVUSER=ksuser
KLSRV_UNATT_KLSVCUSER=svcuser
KLSRV_UNATT_DBMS_TYPE=postgres
KLSRV_UNATT_DBMS_INSTANCE=127.0.0.1
KLSRV_UNATT_DBMS_PORT=5432
KLSRV_UNATT_DB_NAME=kav
KLSRV_UNATT_DBMS_SCHEMA=public
KLSRV_UNATT_DBMS_LOGIN=ksc
KLSRV_UNATT_DBMS_PASSWORD=${DB_PASSWORD:?}
KLSRV_UNATT_IAM_ADDRESS=ksc-server
KLSRV_UNATT_KLIAMUSER=iamuser
KLSRV_UNATT_DBMS_IAM_TYPE=postgres
KLSRV_UNATT_DBMS_IAM_INSTANCE=127.0.0.1
KLSRV_UNATT_DBMS_IAM_PORT=5432
KLSRV_UNATT_DB_IAM_NAME=iam
KLSRV_UNATT_DBMS_IAM_SCHEMA=public
KLSRV_UNATT_DBMS_IAM_LOGIN=ksc
KLSRV_UNATT_DBMS_IAM_PASSWORD=$DB_PASSWORD
ANSWERS
unset DB_PASSWORD
/opt/kaspersky/ksc64/lib/bin/setup/postinstall.pl
systemctl is-active kladminserver_srv
